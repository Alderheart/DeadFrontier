# Gun art

Turns a photo of a gun into pixel art for the game: a side view, pointing right, with a transparent background.

```sh
cd tools/gun-art
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python gun_art.py photos/m1911.jpg --name m1911 --flip --turn 0.5 --compare   # every style on one sheet, in work/
.venv/bin/python gun_art.py photos/m1911.jpg --name m1911 --flip --turn 0.5   # the finished art, in frontend/guns/
```

## How it works

1. **AI cuts the gun out** of the photo (`ai.py`).
2. **AI repaints it**, only in the `painted` styles: the same gun with flatter, bolder shading (`ai.py`).
3. **Code draws the pixels** (`pixelate.py`): shrinks it, sorts it into metal and wood, picks each pixel's tone from the game's own colors, melts specks away and adds the outline.

The colors come from `styles.py`, never from the photo, which is what makes guns from different photos look like one set. Use one style for all of them: `painted-medium`, which Mark picked and is the default.

Both AI models are free and run on your own machine: no account, no key, no cost per image, and no photo is sent anywhere. They download on first use into `~/.cache/dead-frontier-gun-art` (`GUN_ART_MODELS` changes that). Cutting out needs about 0.2 GB of disk and 8 GB of free memory. Repainting needs 5 GB more disk and takes about ten minutes on four processor cores without a graphics card. Its result is kept in `work/`, so trying another style afterwards is instant.

## A good photo

- The whole gun, straight from the side, with nothing in front of it.
- `--flip` if it points left, `--turn` to level it.
- `--no-wood` for guns without wood. Otherwise a brownish photo of a black gun comes out with wooden parts.
- Under a license that lets us use it. This repository is public, so list every photo below.

If the repainted gun has a changed shape, the tool says so. Try another `--seed`.

## Other weapons

The tool works for anything held in the hand. Say what it is with `--what`, which can also ask the AI for a change, and where the art goes with `--folder`:

```sh
.venv/bin/python gun_art.py photos/hammer.jpg --name hammer --folder items --flip \
  --what "claw hammer, with a shiny grey steel head, claw and neck, and only the grip made of brown wood"
```

## Photos

| File | Shows | From | License |
| --- | --- | --- | --- |
| `m1911.jpg` | Springfield M1911-A1, made smaller | [Jan Hrdonka, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:1911A1-JH01.jpg) | Public domain |
| `glock19.jpg` | Glock 19 | [US Bureau of Alcohol, Tobacco, Firearms and Explosives, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Glock_19_(transparent_background).jpg) | Public domain |
| `bobcat.jpg` | Beretta 21A Bobcat in stainless steel, made smaller | [DickClarkMises, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Beretta_21A_Inox.jpg) | CC0 |
| `ruger1022.jpg` | Ruger 10/22 with a wooden stock, made smaller and without its sling rings | [US Bureau of Alcohol, Tobacco, Firearms and Explosives, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Ruger_10-22.jpg) | Public domain |
| `hammer.jpg` | Hultafors claw hammer, made smaller | [Dmitry G, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Hultafors_HHSH_16.JPG) | Public domain |
