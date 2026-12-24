class_name PixelSize
extends RefCounted
## The one size that pixels have on everything in the world, so that it all looks
## drawn at the same scale. map/pixel_size.gdshaderinc has the same number for shaders.

## Pixels to a world unit. People's textures have 40 to a meter of their model, and
## people are drawn 1.21 times that size (ZombieModel.SCALE). The rest follows them.
const PER_UNIT := 40.0 / 1.21


## How many pixels to a meter a model needs that is drawn this many times its size.
static func for_scale(drawn: float) -> float:
	return PER_UNIT * drawn
