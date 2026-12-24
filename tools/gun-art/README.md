# Gun art

Turns a photo of a gun into pixel art for the game: a side view, pointing right, with a transparent background.

```sh
cd tools/gun-art
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt
.venv/bin/python gun_art.py photos/m1911.jpg --name m1911 --length 21.6 --flip --turn 0.5 --compare   # every style on one sheet, in work/
.venv/bin/python gun_art.py photos/m1911.jpg --name m1911 --length 21.6 --flip --turn 0.5   # the finished art, in frontend/guns/
```

## How it works

1. **AI cuts the gun out** of the photo (`ai.py`).
2. **AI repaints it**, only in the `painted` styles: the same gun with flatter, bolder shading (`ai.py`).
3. **Code draws the pixels** (`pixelate.py`): shrinks it, sorts it into metal, wood and black parts, picks each pixel's tone from the game's own colors, melts specks away and adds the outline.

The colors come from `styles.py`, never from the photo, which is what makes guns from different photos look like one set. Use one style for all of them: `painted-medium`, which Mark picked and is the default.

Both AI models are free and run on your own machine: no account, no key, no cost per image, and no photo is sent anywhere. They download on first use into `~/.cache/dead-frontier-gun-art` (`GUN_ART_MODELS` changes that). Cutting out needs about 0.2 GB of disk and 8 GB of free memory. Repainting needs 5 GB more disk and takes about ten minutes on four processor cores without a graphics card. Its result is kept in `work/`, so trying another style afterwards is instant.

## Size

`--length` is how long the real weapon is, in centimeters, from end to end as in the picture. Every weapon is drawn at the same scale, so a small one gets fewer pixels, not smaller ones: the M1911 is 76 pixels wide, the Bobcat 44, and a 94 cm rifle would be 331.

The game needs no setting for it. `Item.real_length()` reads the length back from the width of the picture, `ItemSlot.WEAPON_SCALE` draws all weapons at one scale in the hotbar and inventory, and `test_weapon_sizes` checks the model in the player's hands against it. A weapon too long for its slot is shrunk to fit.

Look the length up, and add it to the table of photos below.

## A good photo

- The whole gun, straight from the side, with nothing in front of it.
- `--flip` if it points left, `--turn` to level it.
- `--no-wood` for guns without wood. Otherwise a brownish photo of a black gun comes out with wooden parts.
- `--stock` for guns with a wooden stock, such as rifles. The AI outlines the wood in black, which otherwise comes out as strips of metal along its edges.
- Under a license that lets us use it. This repository is public, so list every photo below.

A gun of bright steel with large black parts, such as a stainless pistol with rubber grips, gets lighter colors for the steel and darker ones for the grips. The tool sees this from the photo by itself. Say it in `--what` too, or the AI paints the steel too dark:

```sh
.venv/bin/python gun_art.py photos/bobcat.jpg --name bobcat --length 12.5 --flip --no-wood \
  --what "small pistol made of bright, light silver stainless steel, with a black plastic grip"
```

The Ruger 10/22 was made with:

```sh
.venv/bin/python gun_art.py photos/ruger1022.jpg --name ruger1022 --length 94 --stock \
  --what "Ruger 10/22 hunting rifle, with a long brown wooden stock and a thin black steel barrel"
```

If the repainted gun has a changed shape, the tool says so. Try another `--seed`.

## Other weapons

The tool works for anything held in the hand. Say what it is with `--what`, which can also ask the AI for a change, and where the art goes with `--folder`:

```sh
.venv/bin/python gun_art.py photos/hammer.jpg --name hammer --folder items --length 35 --flip \
  --what "claw hammer, with a shiny grey steel head, claw and neck, and only the grip made of brown wood"
```

The pocket knife was made with:

```sh
.venv/bin/python gun_art.py photos/pocket_knife.jpg --name pocket_knife --folder items --length 15 \
  --what "folding pocket knife, opened out straight, with its slim handle on the left and its short plain blade pointing right. The handle is brown wood with a rounded shiny steel cap at each end, and the blade is bright light grey steel, narrower than the handle. It has no hand guard"
```

The lock pick is a small tool and not a weapon, so nothing reads its length back from the picture. It is given as longer than it is, or its hook would be lost in too few pixels:

```sh
.venv/bin/python gun_art.py photos/lock_pick.jpg --name lock_pick --folder items --length 19 --no-wood \
  --what "steel lock pick made all of bright, light silver steel: a wide flat handle on the left, and a flat, light silver shaft as bright as the handle, which ends in a clear upturned hook on the right"
```

## Photos

| File | Shows | Real length | From | License |
| --- | --- | --- | --- | --- |
| `m1911.jpg` | Springfield M1911-A1, made smaller | 21.6 cm | [Jan Hrdonka, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:1911A1-JH01.jpg) | Public domain |
| `glock19.jpg` | Glock 19 | 18.5 cm | [US Bureau of Alcohol, Tobacco, Firearms and Explosives, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Glock_19_(transparent_background).jpg) | Public domain |
| `bobcat.jpg` | Beretta 21A Bobcat in stainless steel, made smaller | 12.5 cm | [DickClarkMises, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Beretta_21A_Inox.jpg) | CC0 |
| `ruger1022.jpg` | Ruger 10/22 with a wooden stock, made smaller and without its sling rings | 94 cm | [US Bureau of Alcohol, Tobacco, Firearms and Explosives, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Ruger_10-22.jpg) | Public domain |
| `hammer.jpg` | Hultafors claw hammer, made smaller | 35 cm, the length it has in the game | [Dmitry G, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Hultafors_HHSH_16.JPG) | Public domain |
| `pocket_knife.jpg` | Imperial pocket knife. The photo shows it half open: the blade was turned out straight, its bottle opener removed, and the blade and handle recolored, or the AI painted a hunting knife | 15 cm open, by its proportions | [Junkyardsparkle, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Imperial_trick_lock_pocket_knife.jpg) | CC0 |
| `lock_pick.jpg` | A hook pick, cut out of a photo of eight tools. The photo ends halfway along the handle, so the other half is a mirror image | 11.5 cm, by its proportions | [Chris Mitchell, Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Lockpicking_Tools.jpg) | Public domain |
