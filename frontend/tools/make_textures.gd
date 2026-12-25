extends SceneTree
## Makes the ground, tree, plant, rug, backyard and roof, floor and wall textures in res://map. Run:
##   tools/godot.sh --script res://tools/make_textures.gd
##   tools/godot.sh --import
##
## Each is drawn as pixel art from a small palette, and those that repeat tile
## seamlessly. A pixel is the same size on all of them (see PixelSize), so the number
## of pixels in one also says how much ground it covers. Grass has several tiles in one
## picture. The ground shader turns each tile one of four ways (picked by its place on
## the map) and dithers neighbouring tiles into each other along their edges, which
## hides the repeat.

## Pixels across one tile of ground, a slab's surface, leaves and bark.
const GROUND := 160
const SLAB := 128
const LEAVES := 128
const BARK := 96


func _init() -> void:
	_save_grass([Color("2f4424"), Color("38512a"), Color("415d2f"), Color("4b6a34"), Color("56763b"), Color("638444")])
	_save_plants()
	_save_rugs()
	_save_windows()
	_save_roof_tiles()
	_save_floors()
	_save_walls()
	_save_yard()
	_save("ground/asphalt", _asphalt(), [Color("55595d"), Color("5e6266"), Color("676b6e"), Color("707477"), Color("7d8083"), Color("95989a")])
	_save("ground/concrete", _concrete(), [Color("6e6a62"), Color("7a766d"), Color("858178"), Color("8f8b82"), Color("9a968c")])
	_save("ground/sidewalk", _sidewalk(), [Color("6e6a62"), Color("7a766d"), Color("858178"), Color("8f8b82"), Color("9a968c"), Color("a5a197")])
	_save("trees/leaves", _leaves(), [Color("1c2a16"), Color("2c4222"), Color("3b5a2c"), Color("4c7036"), Color("5e8540"), Color("7a9e52")])
	_save_foliage()
	_save("trees/bark", _bark(), [Color("2a2018"), Color("3a2c20"), Color("4a3a2c"), Color("5a4734"), Color("6b573f")])
	quit()


# --- Noise that wraps around the tile ---

func _hash(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Smooth value noise with `cells` lattice cells across a tile of `size` pixels, wrapping.
func _noise(x: float, y: float, cells: int, seed_value: int, cells_down := 0, size := 64) -> float:
	var rows := cells if cells_down == 0 else cells_down
	var fx := x / size * cells
	var fy := y / size * rows
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := smoothstep(0.0, 1.0, fx - x0)
	var ty := smoothstep(0.0, 1.0, fy - y0)
	var a := _hash(posmod(x0, cells), posmod(y0, rows), seed_value)
	var b := _hash(posmod(x0 + 1, cells), posmod(y0, rows), seed_value)
	var c := _hash(posmod(x0, cells), posmod(y0 + 1, rows), seed_value)
	var d := _hash(posmod(x0 + 1, cells), posmod(y0 + 1, rows), seed_value)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


func _fbm(x: float, y: float, seed_value: int, size := 64) -> float:
	return _noise(x, y, 4, seed_value, 0, size) * 0.35 + _noise(x, y, 8, seed_value + 1, 0, size) * 0.35 + _noise(x, y, 16, seed_value + 2, 0, size) * 0.3


# --- The textures, as values from 0 to 1 per pixel ---

func _values(size: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(size * size)
	return values


## Blades a pixel wide that lean either way, dark at the foot and light at the tip,
## over soft patches of lighter and darker grass.
func _grass(seed_value: int) -> PackedFloat32Array:
	var values := _values(GROUND)
	for y in GROUND:
		for x in GROUND:
			# The patches are fainter near the edges, where another tile's meet them.
			var from_edge := mini(mini(x, GROUND - 1 - x), mini(y, GROUND - 1 - y))
			var patches := 0.36 + (_fbm(x, y, seed_value, GROUND) * 0.72 - 0.36) * lerpf(0.4, 1.0, smoothstep(0.0, 30.0, from_edge))
			values[y * GROUND + x] = patches + (_noise(x, y, 40, seed_value + 3, 0, GROUND) - 0.5) * 0.16 + (_hash(x, y, seed_value + 1) - 0.5) * 0.06
	for i in 2300:
		var foot := Vector2i(int(_hash(i, 3, seed_value + 4) * GROUND), int(_hash(i, 4, seed_value + 4) * GROUND))
		var length := 3 + int(_hash(i, 5, seed_value + 4) * 4.0)
		var lean := (_hash(i, 6, seed_value + 4) - 0.5) * 1.3
		# Most stand a little out of the grass around them, some far, and some are gaps.
		var lit := _hash(i, 7, seed_value + 4)
		var strength := -0.2 if lit < 0.25 else 0.11 if lit < 0.8 else 0.25
		for step in length:
			var at := posmod(foot.y - step, GROUND) * GROUND + posmod(foot.x + roundi(lean * step), GROUND)
			values[at] += strength * (0.35 + 0.65 * step / (length - 1.0))
	return values


## Tar with stones of one to three pixels in it, light and dark.
func _asphalt() -> PackedFloat32Array:
	var values := _values(GROUND)
	for y in GROUND:
		for x in GROUND:
			values[y * GROUND + x] = 0.25 + _fbm(x, y, 21, GROUND) * 0.42 + (_hash(x, y, 22) - 0.5) * 0.2
	for i in 1500:
		var at := Vector2i(int(_hash(i, 1, 23) * GROUND), int(_hash(i, 2, 23) * GROUND))
		var light := 0.3 if _hash(i, 3, 23) > 0.45 else -0.2
		light *= 0.6 + 0.6 * _hash(i, 4, 23)
		var shape: Array = [[Vector2i.ZERO], [Vector2i.ZERO], [Vector2i.ZERO, Vector2i.RIGHT], [Vector2i.ZERO, Vector2i.DOWN], [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN]][int(_hash(i, 5, 23) * 4.99)]
		for part: Vector2i in shape:
			values[posmod(at.y + part.y, GROUND) * GROUND + posmod(at.x + part.x, GROUND)] += light
	return values


func _concrete() -> PackedFloat32Array:
	var values := _values(GROUND)
	for y in GROUND:
		for x in GROUND:
			var v := 0.35 + _fbm(x, y, 31, GROUND) * 0.4 + (_hash(x, y, 32) - 0.5) * 0.16
			if _hash(x, y, 33) > 0.985:
				v -= 0.22 # small holes
			# Slab joints, two slabs to a tile each way, with a worn lip.
			var from_joint := mini(posmod(x, GROUND / 2), posmod(y, GROUND / 2))
			if from_joint < 2:
				v = 0.05
			elif from_joint == 2:
				v += 0.1
			values[y * GROUND + x] = v
	return values


## The surface of sidewalk slabs. The sidewalk shader cuts slabs out of it and draws
## the joints between them, because slabs come in many widths.
func _sidewalk() -> PackedFloat32Array:
	var values := _values(SLAB)
	for y in SLAB:
		for x in SLAB:
			var v := 0.45 + _fbm(x, y, 41, SLAB) * 0.3 + (_hash(x, y, 42) - 0.5) * 0.1
			# Brushed finish: faint streaks across the slab.
			v += (_hash(0, y, 43) - 0.5) * 0.07 + (_noise(x, y, 6, 44, SLAB, SLAB) - 0.5) * 0.07
			if _hash(x, y, 45) > 0.99:
				v -= 0.16 # small holes
			values[y * SLAB + x] = v
	return values


## Small leaves laid over each other in clumps: light on top, dark in the gaps.
func _leaves() -> PackedFloat32Array:
	const LEAF := ["  21", " 221", "2211", "11  "]
	var clump := func(x: int, y: int) -> float:
		return _noise(x, y, 10, 51, 0, LEAVES) * 0.6 + _noise(x, y, 21, 52, 0, LEAVES) * 0.4
	var values := _values(LEAVES)
	for y in LEAVES:
		for x in LEAVES:
			values[y * LEAVES + x] = clump.call(x, y) * 0.65 + 0.02
	for i in 2600:
		var at := Vector2i(int(_hash(i, 1, 53) * LEAVES), int(_hash(i, 2, 53) * LEAVES))
		var here: float = clump.call(at.x, at.y)
		if here < 0.3:
			continue # a gap one can see into
		# Lit from above, so each clump is lighter at its top.
		var light := here * 1.05 - _noise(at.x, posmod(at.y + 4, LEAVES), 10, 51, 0, LEAVES) * 0.35 + 0.1 + (_hash(i, 3, 53) - 0.5) * 0.3
		var way := int(_hash(i, 4, 53) * 4.0)
		for y in 4:
			for x in 4:
				var part: String = LEAF[y][x]
				if part == " ":
					continue
				var turned: Vector2i = [Vector2i(x, y), Vector2i(3 - x, y), Vector2i(x, 3 - y), Vector2i(3 - x, 3 - y)][way]
				values[posmod(at.y + turned.y, LEAVES) * LEAVES + posmod(at.x + turned.x, LEAVES)] = light + (0.07 if part == "2" else -0.07)
	return values


## The sprays of leaves that tree crowns are put together from (see Foliage). Red is how
## light a pixel is, and the tree gives the color. Around the leaves it is see-through.
func _save_foliage() -> void:
	var sheet := Image.create(int(Foliage.SHEET.x), int(Foliage.SHEET.y), false, Image.FORMAT_RGBA8)
	for kind: String in Foliage.PLACES:
		for i in Foliage.PLACES[kind].size():
			var place: Rect2i = Foliage.PLACES[kind][i]
			var picture := Image.create(place.size.x, place.size.y, false, Image.FORMAT_RGBA8)
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([kind, i])
			match kind:
				"broad":
					_draw_spray(picture, rng, 215, [["  32", " 332", "3321", "221 "], [" 33 ", "3322", "2221", " 21 "], ["33  ", "3322", " 221", "  1 "]])
				"fine":
					_draw_spray(picture, rng, 250, [["32", "21"], ["33 ", " 21"], [" 3", "32", "1 "]])
				"needles":
					_draw_bough(picture, rng)
			sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, place.size), place.position)
	_write(sheet, "trees/foliage")


## Leaves strewn over a round patch, thick in the middle and ragged at the edge. Those
## at the back come first and are the darkest.
func _draw_spray(picture: Image, rng: RandomNumberGenerator, count: int, leaves: Array) -> void:
	var size := picture.get_width()
	var bumps := PackedFloat32Array()
	for i in 9:
		bumps.append(rng.randf_range(0.5, 1.0))
	for i in count:
		var depth := float(i) / count
		var angle := rng.randf()
		var bump := lerpf(bumps[int(angle * 9.0)], bumps[(int(angle * 9.0) + 1) % 9], fposmod(angle * 9.0, 1.0))
		var out := Vector2.from_angle(angle * TAU) * sqrt(rng.randf()) * bump * (size / 2.0 - 4.0)
		var at := Vector2i((out + Vector2.ONE * size / 2.0).round()) - Vector2i(2, 2)
		# Lit from above, like the whole crown.
		var light := 0.14 + depth * 0.46 - out.y / size * 0.3 + rng.randf_range(-0.08, 0.08)
		_draw_leaf(picture, at, leaves[rng.randi() % leaves.size()], light, rng.randf() < 0.5, rng.randf() < 0.3)


func _draw_leaf(picture: Image, at: Vector2i, leaf: Array, light: float, flipped: bool, upside_down: bool) -> void:
	for y in leaf.size():
		var row: String = leaf[leaf.size() - 1 - y if upside_down else y]
		for x in row.length():
			var part := row[row.length() - 1 - x if flipped else x]
			if part != " ":
				_dab(picture, at + Vector2i(x, y), light + (int(part) - 2) * 0.13)


## One pixel of a leaf, in one of a few shades so that it stays pixel art.
func _dab(picture: Image, at: Vector2i, light: float) -> void:
	# The edge stays clear, or a leaf would show on the picture beside it.
	if Rect2i(Vector2i.ZERO, picture.get_size()).grow(-1).has_point(at):
		var shade := clampf(snappedf(light, 0.125), 0.0, 1.0)
		picture.set_pixelv(at, Color(shade, shade, shade))


## A bough of a conifer seen from above. It grows from the left, and its twigs and needles
## get shorter towards the tip on the right.
func _draw_bough(picture: Image, rng: RandomNumberGenerator) -> void:
	var size := picture.get_size()
	var middle := size.y / 2
	for layer in 2:
		for x in range(0, size.x - 10, 5):
			var along := float(x) / size.x
			for side: int in [-1, 1]:
				var length := (size.y / 2.0 - 1.0) * minf(1.0, (1.0 - along) * 1.9 + 0.12) * rng.randf_range(0.7, 1.05) * (1.0 if layer == 0 else 0.8)
				for step in int(length):
					var twig := Vector2i(x + int(step * 0.65) + layer * 2, middle + side * step)
					var light := (0.2 if layer == 0 else 0.45) + step / length * 0.25 + rng.randf_range(-0.08, 0.08)
					_dab(picture, twig, light)
					_dab(picture, twig + Vector2i(1, 0), light + 0.1)
					if step % 2 == 0:
						for needle in rng.randi_range(2, 3):
							_dab(picture, twig + Vector2i(needle + 1, 0), light + 0.05)
							_dab(picture, twig + Vector2i(needle / 2, side * needle), light)
	for x in size.x - 4:
		_dab(picture, Vector2i(x, middle), 0.12)
		if x % 3:
			_dab(picture, Vector2i(x + 1, middle - 1), 0.6)


## Bark: ridges running up the trunk, with darker cracks between them.
func _bark() -> PackedFloat32Array:
	var values := _values(BARK)
	for y in BARK:
		for x in BARK:
			var ridge := _noise(x, y, 24, 61, 6, BARK)
			var v := ridge * 0.6 + _noise(x, y, 12, 62, 4, BARK) * 0.3 + (_noise(x, y, BARK, 63, 24, BARK) - 0.5) * 0.3
			if ridge < 0.3:
				v -= 0.25
			elif _noise(x + 1, y, 24, 61, 6, BARK) < 0.3:
				v += 0.12 # the lit edge of a crack
			values[y * BARK + x] = v
	return values


# --- Grass tiles ---

## Grass comes in several tiles side by side in one picture. They share their
## edges' look, since neighbours are dithered into each other there, so anything
## that stands out keeps to the middle. The shader uses the first ones most.
const GRASS_TILES := Vector2i(4, 2)


func _save_grass(palette: Array) -> void:
	var sheet := Image.create(GROUND * GRASS_TILES.x, GROUND * GRASS_TILES.y, false, Image.FORMAT_RGB8)
	var painters: Array[Callable] = [_leave_plain, _leave_plain, _paint_long_blades, _leave_plain, _paint_clover, _paint_dry, _paint_leaves, _paint_earth]
	for i in painters.size():
		var tile := _draw(_grass(11 + i * 100), palette)
		painters[i].call(tile, 500 + i)
		sheet.blit_rect(tile, Rect2i(0, 0, GROUND, GROUND), Vector2i(i % GRASS_TILES.x, i / GRASS_TILES.x) * GROUND)
	_write(sheet, "ground/grass")


func _leave_plain(_tile: Image, _seed_value: int) -> void:
	pass


## How strongly a tile's own marks show at a pixel: blobs that fade out towards
## the edges, from 0 to 1.
func _patch(x: int, y: int, seed_value: int) -> float:
	var from_middle := Vector2(x - GROUND / 2.0, y - GROUND / 2.0).length() / (GROUND / 2.0)
	return clampf(_noise(x, y, 5, seed_value, 0, GROUND) * 0.7 + _noise(x, y, 12, seed_value + 1, 0, GROUND) * 0.5 - smoothstep(0.35, 0.95, from_middle) * 0.8, 0.0, 1.0)


## Fans of longer blades, lit at the tips.
func _paint_long_blades(tile: Image, seed_value: int) -> void:
	const SHADES := [Color("2f4424"), Color("38512a"), Color("415d2f"), Color("4b6a34"), Color("56763b"), Color("6f9149")]
	for i in 34:
		var foot := Vector2(_hash(i, 1, seed_value), _hash(i, 2, seed_value)) * GROUND
		for blade in 6:
			var lean := (blade - 2.5) / 2.5 + (_hash(i, blade, seed_value + 1) - 0.5) * 0.4
			var length := 11 - int(absf(lean) * 4.0) + int(_hash(i, blade, seed_value + 2) * 3.0)
			for step in length:
				var up := step / (length - 1.0)
				_dot(tile, Vector2i(roundi(foot.x + lean * (1.0 + up * up * 5.0)), int(foot.y) - step), SHADES[int(up * 5.0)])


## Clover: small leaves in threes, close together, and a few white heads.
func _paint_clover(tile: Image, seed_value: int) -> void:
	const STEP := 5
	for y in range(0, GROUND, STEP):
		for x in range(0, GROUND, STEP):
			if _patch(x, y, seed_value) < 0.3 or _hash(x, y, seed_value + 2) < 0.2:
				continue
			var at := Vector2i(x + int(_hash(x, y, seed_value + 3) * 3), y + int(_hash(x, y, seed_value + 4) * 3))
			var light := Color("5b8a45") if _hash(x, y, seed_value + 5) > 0.5 else Color("48753a")
			for leaf: Vector2i in [Vector2i(1, 0), Vector2i(0, 2), Vector2i(3, 2)]:
				_dot(tile, at + leaf, light.lightened(0.12))
				_dot(tile, at + leaf + Vector2i(1, 0), light)
				_dot(tile, at + leaf + Vector2i(0, 1), light)
				_dot(tile, at + leaf + Vector2i(1, 1), light.darkened(0.2))
			_dot(tile, at + Vector2i(2, 2), Color("2c4425"))
			_dot(tile, at + Vector2i(2, 4), Color("2c4425"))
			if _hash(x, y, seed_value + 6) > 0.96:
				for part: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(1, 2)]:
					_dot(tile, at + part, Color("c9cdb4") if part.y < 2 else Color("9ba088"))


## Grass gone to straw.
func _paint_dry(tile: Image, seed_value: int) -> void:
	for y in GROUND:
		for x in GROUND:
			if _patch(x, y, seed_value) * 1.3 - 0.25 > _hash(x, y / 5, seed_value + 2):
				var light := tile.get_pixel(x, y).get_luminance()
				tile.set_pixel(x, y, Color("57522c") if light < 0.3 else Color("676034") if light < 0.38 else Color("787040"))


## Fallen leaves with a stalk and a darker side, thinly strewn.
func _paint_leaves(tile: Image, seed_value: int) -> void:
	const LEAF := [" 11 ", "1112", "1132", " 32 ", "3   "]
	for i in 34:
		var at := Vector2i(int(_hash(i, 1, seed_value) * GROUND), int(_hash(i, 2, seed_value) * GROUND))
		var color: Color = [Color("7a5a30"), Color("8a6a35"), Color("6b4428"), Color("94793f")][i % 4]
		var way := int(_hash(i, 3, seed_value) * 4.0)
		for y in LEAF.size():
			for x in 4:
				var part: String = LEAF[y][x]
				if part == " ":
					continue
				var turned: Vector2i = [Vector2i(x, y), Vector2i(-x, y), Vector2i(y, x), Vector2i(-y, -x)][way]
				_dot(tile, at + turned, color.darkened([0.0, 0.0, 0.18, 0.38][int(part)]))


## A worn spot where the earth shows, with a few small stones.
func _paint_earth(tile: Image, seed_value: int) -> void:
	var stones: Array[Vector2i] = []
	for y in GROUND:
		for x in GROUND:
			var bare := _patch(x, y, seed_value) + (_hash(x / 2, y / 3, seed_value + 2) - 0.5) * 0.16 + (_hash(x, y, seed_value + 8) - 0.5) * 0.08
			if bare > 0.42:
				var shade := int((_fbm(x, y, seed_value + 3, GROUND) * 0.8 + _noise(x, y, 60, seed_value + 9, 0, GROUND) * 0.25 + (_hash(x, y, seed_value + 6) - 0.5) * 0.25) * 5.0)
				tile.set_pixel(x, y, [Color("40362a"), Color("4a3f30"), Color("554837"), Color("5f523f"), Color("6b5d48")][clampi(shade, 0, 4)])
				if _hash(x, y, seed_value + 7) > 0.996:
					stones.append(Vector2i(x, y))
	for at in stones:
		for part: Array in [[0, 0, "95908a"], [1, 0, "85807a"], [0, 1, "85807a"], [1, 1, "6d6862"], [2, 1, "5f5a54"], [1, 2, "332b21"], [0, 2, "332b21"]]:
			_dot(tile, at + Vector2i(part[0], part[1]), Color(part[2]).darkened(0.35 * _hash(at.x, at.y, seed_value + 10)))


func _dot(image: Image, at: Vector2i, color: Color) -> void:
	image.set_pixel(posmod(at.x, image.get_width()), posmod(at.y, image.get_height()), color)


# --- Tufts and flowers ---

## One small picture for each tuft or flower, standing on its bottom row. Rows
## are short tufts, tall tufts, and flowers twice; PlantBed lists the same.
const PLANT_SIZE := 32
const PLANTS := Vector2i(8, 4)
const BLADES := [Color("2f4424"), Color("3d592c"), Color("4b6a34"), Color("5d7f40"), Color("75984f")]
## Flower heads: 1 is a petal, 2 its shaded side and 3 the middle.
const HEADS := {
	"star": ["  1 1  ", " 11111 ", "1113111", " 13332 ", "1123222", " 12221 ", "  2 2  "],
	"round": [" 1111 ", "113311", "133331", "123322", " 2222 "],
	"spike": ["  3  ", " 13  ", " 112 ", "1311 ", " 1122", "3112 ", "11322", " 1122", " 112 ", "  2  "],
}
## Head shape, petals, their shaded side, and the middle, for each kind of flower.
const FLOWERS := [
	["star", Color("e8e6d8"), Color("bbb9a8"), Color("d9a832")], # daisy
	["round", Color("e3bd38"), Color("b88a24"), Color("f0d768")], # dandelion
	["star", Color("8566b0"), Color("5f4688"), Color("d8b848")], # violet
	["round", Color("c8402f"), Color("8f2a24"), Color("3a2422")], # poppy
	["star", Color("5a80c8"), Color("3f5c98"), Color("a9bfe6")], # cornflower
	["star", Color("d684a6"), Color("a65a7e"), Color("e6cf72")], # aster
	["spike", Color("d9a63a"), Color("a87a28"), Color("e8c765")], # goldenrod
	["spike", Color("9a7cc4"), Color("6f5598"), Color("b9a2da")], # lavender
]


func _save_plants() -> void:
	var sheet := Image.create(PLANT_SIZE * PLANTS.x, PLANT_SIZE * PLANTS.y, false, Image.FORMAT_RGBA8)
	for column in PLANTS.x:
		for row in PLANTS.y:
			var rng := RandomNumberGenerator.new()
			rng.seed = 900 + row * PLANTS.x + column
			var picture := Image.create(PLANT_SIZE, PLANT_SIZE, false, Image.FORMAT_RGBA8)
			match row:
				0:
					_draw_tuft(picture, rng, rng.randi_range(13, 16), 9, 16, 7.6)
				1:
					_draw_tuft(picture, rng, rng.randi_range(15, 19), 17, 28, 9.0)
				_:
					_draw_tuft(picture, rng, 9, 6, 10, 8.0)
					_draw_flowers(picture, rng, FLOWERS[column])
			sheet.blit_rect(picture, Rect2i(0, 0, PLANT_SIZE, PLANT_SIZE), Vector2i(column, row) * PLANT_SIZE)
	_write(sheet, "plants/plants")


## Blades fanning out from the foot, dark there and light at the tips.
func _draw_tuft(picture: Image, rng: RandomNumberGenerator, blades: int, low: int, high: int, spread: float) -> void:
	for i in blades:
		var lean := lerpf(-1.0, 1.0, (i + 0.5) / blades) + rng.randf_range(-0.14, 0.14)
		var length := rng.randi_range(low, high) - int(absf(lean) * low * 0.4)
		var lit := rng.randi_range(-1, 0)
		var last := PLANT_SIZE / 2
		for step in length:
			var up := float(step) / maxf(length - 1, 1)
			var x := PLANT_SIZE / 2.0 + lean * (3.4 + up * up * spread)
			var column := clampi(int(x), 0, PLANT_SIZE - 1)
			if step == 0:
				last = column
			# A blade that bends more than a pixel at once is joined up along the row.
			for part in range(mini(last + 1, column), maxi(last - 1, column) + 1):
				picture.set_pixel(part, PLANT_SIZE - 1 - step, BLADES[clampi(int(up * BLADES.size()) + lit, 0, BLADES.size() - 1)])
			last = column


func _draw_flowers(picture: Image, rng: RandomNumberGenerator, flower: Array) -> void:
	var head: Array = HEADS[flower[0]]
	var places := [6, 15, 25] if rng.randf() < 0.6 else [10, 22]
	for x: int in places:
		var top := rng.randi_range(2, 13)
		for y in range(top + head.size() / 2, PLANT_SIZE):
			picture.set_pixel(clampi(int(lerpf(x, 16, pow(float(y - top) / (PLANT_SIZE - top), 1.6))), 0, PLANT_SIZE - 1), y, BLADES[1 + int(y < 20)])
		for down in head.size():
			for right: int in head[down].length():
				if head[down][right] != " ":
					picture.set_pixel(clampi(x - head[down].length() / 2 + right, 0, PLANT_SIZE - 1), top + down, flower[int(head[down][right])])


# --- Drawing it ---

# --- Rugs ---

## Three rugs, one under the other. Their places are in FurnitureRules.RUGS.
func _save_rugs() -> void:
	var places := FurnitureRules.RUGS
	var picture := Image.create(136, 316, false, Image.FORMAT_RGBA8)
	for rug: String in places:
		var place := Rect2i(places[rug])
		for y in place.size.y:
			for x in place.size.x:
				var color: Color = call("_%s_rug" % rug, Vector2i(x, y), place.size)
				if color.a > 0.0:
					# The weave: rows a touch lighter and darker, and a few worn threads.
					var light := (0.03 if y % 2 else -0.03) + (_hash(x, y, 71) - 0.5) * 0.09
					color = color.lightened(light) if light > 0.0 else color.darkened(-light)
				picture.set_pixel(place.position.x + x, place.position.y + y, color)
	# Light switches: a pale plate with a darker edge, so it shows on a pale wall.
	var plate := Rect2i(FurnitureRules.SWITCH)
	picture.fill_rect(plate, Color("8a8474"))
	picture.fill_rect(plate.grow(-1), Color("f3efe2"))
	picture.fill_rect(Rect2i(plate.position + Vector2i(2, 2), Vector2i(2, 2)), Color("cfc8b4"))
	picture.fill_rect(Rect2i(plate.position + Vector2i(2, 4), Vector2i(2, 2)), Color("5f5a4e"))
	for painting: String in FurnitureRules.PAINTINGS:
		var place := Rect2i(FurnitureRules.PAINTINGS[painting])
		for y in place.size.y:
			for x in place.size.x:
				picture.set_pixel(place.position.x + x, place.position.y + y, _framed(painting, Vector2i(x, y), place.size))
	_write(picture, "houses/rugs")


## Every kind of window in every look, for Windows. A white frame with a bar across
## or up the middle, and behind the glass what the house has: nothing, curtains or
## blinds. Some have been smashed or boarded up since. Pointed ones have stained
## glass instead. Its alpha is how much glass hides
## of what is behind it. A hole keeps a little, or the import would change its color.
func _save_windows() -> void:
	var picture := Image.create(int(Windows.PICTURE_SIZE.x), int(Windows.PICTURE_SIZE.y), false, Image.FORMAT_RGBA8)
	for kind: String in Windows.KINDS:
		var measures: Dictionary = Windows.KINDS[kind]
		var size := Vector2i((Vector2(measures.width, measures.top - measures.bottom) * Windows.PIXELS).round())
		for look in Windows.LOOKS.size():
			for y in size.y:
				for x in size.x:
					picture.set_pixel(look * Windows.COLUMN + x, measures.row + y, _window(kind, Windows.LOOKS[look], Vector2i(x, y), size))
	_write(picture, "houses/windows")


func _window(kind: String, look: String, at: Vector2i, size: Vector2i) -> Color:
	const FRAME := 4
	const WHITE := Color("d9d5c8")
	const SHADE := Color("9b978b")
	if look == "boarded":
		var board := _board(at, size)
		if board.a > 0.0:
			return board
	var edge := mini(mini(at.x, size.x - 1 - at.x), mini(at.y, size.y - 1 - at.y))
	var is_round: bool = Windows.KINDS[kind].get("round", false)
	if is_round:
		# The frame goes round the top.
		var spot := Vector2(at.x + 0.5, size.y - at.y - 0.5) / Windows.PIXELS
		var shape := Windows.shape_of(Windows.KINDS[kind])
		var away := INF
		for i in shape.size():
			away = minf(away, Geometry2D.get_closest_point_to_segment(spot, shape[i - 1], shape[i]).distance_to(spot))
		edge = int(away * Windows.PIXELS) if Geometry2D.is_point_in_polygon(spot, shape) else 0
	if edge < FRAME:
		return SHADE if edge == FRAME - 1 else WHITE.darkened(0.08 if _hash(at.x, at.y, 81) > 0.85 else 0.0)
	# A wide one has a big pane between two narrow ones; a sash slides up behind its top half.
	var bars: Array[int] = []
	if kind == "wide":
		bars = [size.x / 4, size.x * 3 / 4]
	for bar in bars:
		if absi(at.x - bar) <= 1:
			return WHITE if at.x <= bar else SHADE
	var is_display := kind.begins_with("display")
	# The sash of a round one stops where its top begins.
	if is_round and absi(at.y - roundi((Windows.KINDS[kind].top - Windows.KINDS[kind].spring) * Windows.PIXELS)) <= 1:
		return WHITE
	var slides: bool = (is_round or not Windows.KINDS[kind].has("spring")) and not is_display and (kind != "wide" or at.x < bars[0] or at.x > bars[1])
	if slides and absi(at.y - size.y / 2) <= 1:
		return WHITE if at.y <= size.y / 2 else SHADE
	if look == "broken":
		return _broken_glass(at, size)
	if Windows.KINDS[kind].has("spring") and not is_round:
		return _stained_glass(Windows.LOOKS.find(look) % 3, at, size)
	# Glass: the night sky, with a paler streak across it.
	var glass := Color("33475a").lerp(Color("1f2c3a"), float(at.y) / size.y)
	glass.a = 0.2
	var streak := posmod(at.x + at.y, 46)
	if look == "blinds":
		glass = Color("8d8876") if at.y % 4 < 3 else Color("4c4a42")
	elif look == "curtains":
		var from_side := mini(at.x, size.x - 1 - at.x)
		if from_side < size.x * (0.3 - 0.08 * float(at.y) / size.y) or at.y < FRAME + 5:
			glass = [Color("8a7f6c"), Color("9d927d"), Color("766c5b")][(from_side / 2) % 3]
	if streak < 7 or streak == 9 or streak == 10:
		var solid := glass.a
		glass = glass.lerp(Color("9db4c4"), 0.32)
		glass.a = maxf(solid, 0.34)
	# The frame's shadow along the top.
	return glass.darkened(0.35) if at.y < FRAME + 2 else glass


## Colored panes in lead, in one of three designs: a border, a lattice of diamonds in two
## halves, and something in the middle of it, a cross, a flower or a star.
func _stained_glass(design: int, at: Vector2i, size: Vector2i) -> Color:
	const LEAD := Color("17181b")
	const PANES := [
		[Color("27509a"), Color("3a6db8"), Color("1d3f7d"), Color("5a8fcb")],
		[Color("2f7a55"), Color("48976a"), Color("235f45"), Color("7fb37a")],
		[Color("6a3a8c"), Color("8453a4"), Color("50307a"), Color("a77dbb")],
	]
	const BORDERS := [Color("b8322f"), Color("c98a2b"), Color("b8322f")]
	const GOLD := Color("e6b740")
	const RUBY := Color("c23a34")
	var from_side := mini(at.x, size.x - 1 - at.x)
	var from_middle := Vector2(at.x - (size.x - 1) / 2.0, at.y - size.y * 0.46)
	var shade := lerpf(0.86, 1.14, _hash(at.x / 2, at.y / 2, 91))
	# The picture in the middle.
	var far := from_middle.length()
	if far < 13.0:
		if far > 11.4:
			return LEAD
		var spot := from_middle.abs()
		var shown := (spot.x < 2.0 and spot.y < 9.0) or (absf(from_middle.y + 3.0) < 2.0 and spot.x < 6.5)
		if design == 1:
			shown = far < 3.0 or far < 9.5 and absf(sin(from_middle.angle() * 3.0)) > 0.45
		elif design == 2:
			shown = spot.x + spot.y * 0.42 < 4.4 or spot.y + spot.x * 0.42 < 4.4
		if shown:
			return (GOLD if design != 1 or far >= 3.0 else RUBY) * Color(shade, shade, shade)
		return (Color("f0e3bd") if design == 1 else RUBY) * Color(shade, shade, shade)
	# The border, in short panes.
	var edge := mini(from_side, size.y - 1 - at.y)
	if edge < 9:
		if edge == 8 or at.y % 10 == 0:
			return LEAD
		var other: Color = BORDERS[design] if (at.y / 10) % 2 == 0 else GOLD
		return other * Color(shade, shade, shade)
	if absf(from_middle.x) < 1.0:
		return LEAD
	var one := at.x + at.y
	var two := at.x - at.y + 400
	if one % 11 == 0 or two % 11 == 0:
		return LEAD
	var pane: Color = PANES[design][int(_hash(one / 11, two / 11, 92 + design) * 3.99)]
	return pane * Color(shade, shade, shade)


## A dark hole with what is left of the glass around it.
func _broken_glass(at: Vector2i, size: Vector2i) -> Color:
	var off := (Vector2(at) - Vector2(size) * Vector2(0.46, 0.5)) / (Vector2(size) * 0.5)
	var around := off.angle() / TAU + 0.5
	# Eleven points, each reaching in by its own amount.
	var point := around * 11.0
	var reach := lerpf(0.42 + 0.35 * _hash(int(point) % 11, 0, 83), 0.95, absf(fposmod(point, 1.0) - 0.5) * 2.0)
	var far := maxf(absf(off.x), absf(off.y))
	if far < reach:
		return Color(Color("0c0f13"), 0.02)
	return Color(Color("8fa6b5"), 0.85) if far < reach + 0.07 else Color(Color("3f566a"), 0.55)


## Three planks nailed across, a little askew. Clear between them.
func _board(at: Vector2i, size: Vector2i) -> Color:
	const WOOD := [Color("7a5c3e"), Color("8a6a48"), Color("6d5137")]
	var third := size.y / 3.0
	for i in 3:
		var slant: float = (at.x - size.x / 2.0) * [0.05, -0.07, 0.03][i]
		var down: float = at.y - (i + 0.5) * third - slant
		if absf(down) > third * 0.34:
			continue
		if absf(down) > third * 0.34 - 1.0:
			return Color("4a3625")
		var nail := absi(mini(at.x, size.x - 1 - at.x) - 3) < 1 and absf(down) < 1.0
		return Color("2c2c2e") if nail else WOOD[int(_hash(at.x / 9, int(down) + i * 20, 85) * 2.99)]
	return Color.TRANSPARENT


## Red and navy, with a patterned border, a medallion in the middle and fringes
## at both ends.
func _persian_rug(at: Vector2i, size: Vector2i) -> Color:
	const RED := Color("7d2a2a")
	const DARK := Color("571d22")
	const NAVY := Color("27344f")
	const CREAM := Color("d3bf94")
	const GOLD := Color("b3873f")
	const TEAL := Color("4a7272")
	const FRINGE := 4
	if at.x < FRINGE or at.x >= size.x - FRINGE:
		return CREAM if at.y % 3 != 2 and at.y > 0 and at.y < size.y - 1 else Color.TRANSPARENT
	var p := Vector2i(at.x - FRINGE, at.y)
	var s := Vector2i(size.x - FRINGE * 2, size.y)
	# The same in all four quarters.
	var q := Vector2i(mini(p.x, s.x - 1 - p.x), mini(p.y, s.y - 1 - p.y))
	var edge := mini(q.x, q.y)
	var along := q.y if q.x < q.y else q.x
	if edge < 2:
		return DARK
	if edge == 2 or edge == 13:
		return GOLD
	if edge < 13:
		# Diamonds and small crosses in turn.
		var step := along % 12 - 6
		var off := absi(step) + absi(edge - 8)
		if off <= 1:
			return GOLD
		if off <= 3:
			return RED
		if off == 4:
			return CREAM
		return TEAL if absi(step) == 6 and absi(edge - 8) < 2 else NAVY
	if edge == 14:
		return NAVY
	var from := (Vector2(p) - Vector2(s - Vector2i.ONE) / 2.0).abs()
	var far := from.x * 0.62 + from.y
	if far < 25.0:
		if far > 23.0:
			return CREAM
		if far > 17.0:
			return NAVY if int(from.x + from.y) % 5 else GOLD
		if far > 15.5:
			return GOLD
		if far > 7.0:
			return TEAL if absf(from.x - from.y) > 2.5 else CREAM
		return GOLD if far > 5.0 else RED
	# Corner pieces, and flowers strewn over the rest.
	var corner := Vector2(q) - Vector2(15, 15)
	if corner.x * 0.75 + corner.y < 15.0:
		return CREAM if corner.x * 0.75 + corner.y > 13.6 else (GOLD if (q.x + q.y) % 6 == 0 else NAVY)
	var flower := Vector2i(posmod(q.x, 11) - 5, posmod(q.y + (q.x / 11 % 2) * 5, 11) - 5)
	var petals := absi(flower.x) + absi(flower.y)
	if petals == 0:
		return GOLD
	return CREAM if petals == 1 else (DARK if petals == 3 and flower.x * flower.y != 0 else RED)


## Braided in rings, as in an old farmhouse.
func _round_rug(at: Vector2i, size: Vector2i) -> Color:
	const RINGS := ["4f6b6a", "c9bb98", "a65a3a", "c9bb98", "3c4f5c", "b58a4a", "c9bb98", "7c3f33"]
	const RING := 6.0
	var off := Vector2(at) - Vector2(size - Vector2i.ONE) / 2.0
	var far := off.length()
	if far > size.x / 2.0:
		return Color.TRANSPARENT
	var ring := int(far / RING)
	var color := Color(RINGS[ring % RINGS.size()])
	var across := fposmod(far, RING)
	if across < 1.0 and ring > 0:
		return color.darkened(0.4)
	# Strands that slant across each ring, the other way in every second one.
	var round_by := off.angle() / TAU * maxf(roundf(far * TAU / 7.0), 1.0)
	var strand := fposmod(round_by + across / RING * (0.8 if ring % 2 else -0.8), 1.0)
	return color.darkened(0.2) if strand < 0.3 else color


## Cream wool with bands of stripes, zigzags and diamonds, and a short fringe.
func _striped_rug(at: Vector2i, size: Vector2i) -> Color:
	const WOOL := Color("b3a994")
	const DARK := Color("3a3d42")
	const RUST := Color("a8603c")
	const BLUE := Color("5f7f8c")
	const FRINGE := 3
	if at.x < FRINGE or at.x >= size.x - FRINGE:
		return WOOL.darkened(0.08) if at.y % 4 < 2 else Color.TRANSPARENT
	# The bands run across it, the same from both ends.
	var x := mini(at.x, size.x - 1 - at.x) - FRINGE
	var wave := absi(at.y % 12 - 6)
	if x < 3:
		return DARK
	if x >= 6 and x < 9:
		return RUST
	if x >= 12 and x < 24:
		var zigzag := x - 12 - wave
		return DARK if zigzag >= 1 and zigzag < 4 else (BLUE if zigzag >= 4 else WOOL)
	if x >= 24 and x < 26:
		return BLUE
	if x >= 29 and x < 31:
		return RUST
	if x >= 34:
		var middle := (size.x - FRINGE * 2) / 2.0 - 0.5 - x
		var diamond := middle + absf(fposmod(at.y + 0.5, 25.4) - 12.7) * 1.35
		if diamond < 15.5:
			if diamond > 12.5:
				return DARK
			return RUST if diamond < 4.0 else (WOOL if diamond > 9.0 else BLUE)
	return WOOL


# --- Paintings, for walls. They share the rugs' picture, so they cost no extra drawing. ---

const FRAMES := { "lake": "8a6428", "flowers": "4a3020", "ship": "6b4a2c" }


## A painting with its frame: 3 pixels of wood, lit from above, and a dark line inside it.
func _framed(painting: String, at: Vector2i, size: Vector2i) -> Color:
	const FRAME := 4
	var wood := Color(FRAMES[painting])
	var edge := mini(mini(at.x, size.x - 1 - at.x), mini(at.y, size.y - 1 - at.y))
	if edge == FRAME - 1:
		return wood.darkened(0.65)
	if edge < FRAME - 1:
		var lit := edge == at.y or edge == at.x
		return wood.lightened([0.12, 0.38, 0.2][edge]) if lit else wood.darkened([0.35, 0.05, 0.2][edge])
	var inside := size - Vector2i.ONE * FRAME * 2
	var color: Color = call("_paint_" + painting, at - Vector2i.ONE * FRAME, inside)
	var stroke := (_hash(at.x / 2, at.y, 83) - 0.5) * 0.12
	return color.lightened(stroke) if stroke > 0.0 else color.darkened(-stroke)


## Mountains behind a lake at dusk, with pines on the shore.
func _paint_lake(at: Vector2i, size: Vector2i) -> Color:
	var shore := int(size.y * 0.6)
	var up := at.y
	var in_water := at.y > shore
	if in_water:
		up = shore - (at.y - shore) # the water mirrors what is above it
	# Pines on both sides, the nearest thing.
	for pine: Vector2i in [Vector2i(4, 21), Vector2i(10, 15), Vector2i(size.x - 5, 23), Vector2i(size.x - 12, 14), Vector2i(size.x - 17, 9)]:
		var down := at.y - (shore + 2 - pine.y)
		if down >= 0 and at.y <= shore + 2 and absi(at.x - pine.x) <= down / 4 + (down % 4) / 2:
			return Color("1f3a30") if at.x > pine.x else Color("31543f")
	if at.y >= size.y - 4 + int(_hash(at.x / 3, 0, 84) * 2.0):
		return Color("3c5a34")
	var color := Color("e8a765")
	if up < shore * 0.3:
		color = Color("5f7fa6")
	elif up < shore * 0.5:
		color = Color("a59ab0")
	elif up < shore * 0.7:
		color = Color("dfa98c")
	var far := shore * 0.35 + absf(at.x - size.x * 0.4) * 0.62 + (_hash(at.x / 2, 1, 85) - 0.5) * 2.0
	if up > far:
		color = Color("eef0f2") if up < far + 4.0 and far < shore * 0.62 else Color("5c6a8c") if at.x < size.x * 0.4 else Color("465273")
	var near := shore * 0.66 + absf(at.x - size.x * 0.8) * 0.4
	if up > near:
		color = Color("35506b")
	if in_water:
		color = color.lerp(Color("2f5672"), 0.45)
		if (at.y - shore) % 4 == 2 and _hash(at.x / 5, at.y, 86) > 0.5:
			color = color.lightened(0.25)
	return color


## Red, yellow and white flowers in a blue vase on a table.
func _paint_flowers(at: Vector2i, size: Vector2i) -> Color:
	var middle := size.x / 2
	for flower: Array in [[Vector2i(0, 8), "c23b32"], [Vector2i(-7, 11), "e3b23c"], [Vector2i(7, 10), "ece4d2"], [Vector2i(-4, 17), "ece4d2"], [Vector2i(4, 17), "c23b32"], [Vector2i(9, 18), "e3b23c"], [Vector2i(-9, 19), "b34a78"]]:
		var from: Vector2 = Vector2(at - Vector2i(middle, 0) - flower[0])
		var out := from.length()
		if out < 1.2:
			return Color("5a3a1c")
		if out < 3.9 and out < 3.3 + 0.8 * cos(from.angle() * 5.0):
			return Color(flower[1]).darkened(0.22 if from.y > 1.0 else 0.0)
	var off := absi(at.x - middle)
	if at.y >= 25 and at.y < 36 and off <= 4 + int(3.0 * sin((at.y - 25) / 11.0 * PI)):
		if at.y == 28:
			return Color("e6e2d4")
		return Color("7fa3c4") if at.x - middle in [-3, -4] else Color("2e557d")
	if at.y > 8 and at.y < 25 and off < (at.y - 4) / 2 and _hash(at.x, at.y / 2, 87) > 0.42:
		return Color("3e6b3a") if _hash(at.x, at.y, 88) > 0.5 else Color("2a4b2c")
	if at.y >= 33:
		return Color("8c5a34") if at.y > 33 else Color("5e3a22")
	return Color("c9ad7c").lerp(Color("7a6448"), clampf(float(at.x + at.y) / (size.x + size.y), 0.0, 1.0))


## A sailing ship on a rough green sea.
func _paint_ship(at: Vector2i, size: Vector2i) -> Color:
	var sea := int(size.y * 0.66) + roundi(sin(at.x * 0.55) * 1.2)
	if at.y >= sea:
		if at.y == sea or (at.y - sea) % 4 == 3 and _hash(at.x / 3, at.y, 89) > 0.55:
			return Color("c8dcd6")
		return Color("2f6466") if at.y < sea + 4 else Color("1f4a52")
	var middle := size.x / 2
	var x := at.x - middle
	# The hull, longer at the top.
	var deck := int(size.y * 0.56)
	if at.y >= deck and absi(x) <= 11 - (at.y - deck):
		return Color("c79a4c") if at.y == deck else Color("4a2c1a")
	for mast: Array in [[-6, 6, 4], [1, 2, 5], [7, 7, 3]]:
		var from: int = at.x - middle - mast[0]
		if at.y >= mast[1] and at.y < deck:
			if at.y < mast[1] + 1:
				return Color("b03a2e") if from in [0, 1, 2] else _ship_sky(at, size)
			# Two sails, bulging to the right.
			var down: int = (at.y - mast[1] - 2) % 7
			if at.y > mast[1] + 1 and at.y < deck - 1 and down < 6 and from >= -mast[2] + 1 and from <= mast[2] - (1 if down in [0, 5] else 0):
				return Color("f0e6cc") if from < mast[2] - 2 else Color("cdbb94")
			if from == 0:
				return Color("4a2c1a")
	return _ship_sky(at, size)


func _ship_sky(at: Vector2i, size: Vector2i) -> Color:
	var cloud := _noise(at.x * 1.6, at.y * 3.2, 6, 90)
	if cloud > 0.62:
		return Color("e9e0cb")
	return Color("6f93a8").lerp(Color("c9c3a8"), float(at.y) / size.y)


# --- Roofs ---

const ROOF_SIZE := 232
## Each kind of roof tile: the least and most pixels from one row to the next, and
## across a tile. In the order of RoofMaker.Cover.
const ROOF_TILES := [[9, 13, 9, 22], [14, 20, 14, 31], [16, 18, 13, 16]]


## A square for each kind of roof tile, and one of gravel for flat roofs, side by
## side. These are not colors: see houses/roof.gdshader for what they hold.
func _save_roof_tiles() -> void:
	var picture := Image.create(ROOF_SIZE * (ROOF_TILES.size() + 1), ROOF_SIZE, false, Image.FORMAT_RGB8)
	for kind in ROOF_TILES.size():
		var rng := RandomNumberGenerator.new()
		rng.seed = 90 + kind
		var number := 0
		var rows := _roof_cuts(rng, ROOF_TILES[kind][0], ROOF_TILES[kind][1])
		for row in rows.size() - 1:
			var cuts := _roof_cuts(rng, ROOF_TILES[kind][2], ROOF_TILES[kind][3])
			# Each row starts somewhere else, so its joints are not above the last row's.
			var shift := rng.randi_range(0, ROOF_SIZE - 1)
			for i in cuts.size() - 1:
				number += 1
				# A few hang a little lower than the rest of their row.
				var slip := rng.randi_range(1, 2) if kind < 2 and rng.randf() < 0.24 else 0
				_paint_roof_tile(picture, kind, Rect2i(cuts[i] + shift, rows[row], cuts[i + 1] - cuts[i], rows[row + 1] - rows[row]), number * 37 % 256, slip)
	for y in ROOF_SIZE:
		for x in ROOF_SIZE:
			var light := 0.55 + (_hash(x, y, 95) - 0.5) * 0.16 + (_hash(x / 2, y / 2, 98) - 0.5) * 0.12 + (_noise(x, y, 14, 96, 0, ROOF_SIZE) - 0.5) * 0.06
			picture.set_pixel(ROOF_SIZE * ROOF_TILES.size() + x, y, Color(snappedf(light, 0.06), _hash(x / 2, y / 2, 97), 0.0))
	_write(picture, "houses/roof_tiles")


## Cuts the width of a square into pieces of random size, from `least` to `most`.
func _roof_cuts(rng: RandomNumberGenerator, least: int, most: int) -> PackedInt32Array:
	var cuts := PackedInt32Array([0])
	while ROOF_SIZE - cuts[-1] > most:
		var next := cuts[-1] + rng.randi_range(least, most)
		# The rest must still be enough for a whole one.
		cuts.append(mini(next, ROOF_SIZE - least))
	cuts.append(ROOF_SIZE)
	return cuts


func _paint_roof_tile(picture: Image, kind: int, box: Rect2i, number: int, slip: int) -> void:
	for y in box.size.y:
		for x in box.size.x:
			var light := 0.62 + (_hash(box.position.x + x, box.position.y + y, 91) - 0.5) * 0.09
			# Shingles are gritty, and slates split in streaks along their length.
			if kind == 0:
				light += (_hash((box.position.x + x) / 2, (box.position.y + y) / 2, 92) - 0.5) * 0.09
			elif kind == 1:
				light += (_hash(box.position.x + x, (box.position.y + y) / 6, 93) - 0.5) * 0.08
			var from_foot := box.size.y - 1 - y - slip
			# Some have a corner broken off.
			if kind < 2 and number % 9 == 0 and x + from_foot < 4:
				from_foot = -1
			if kind == 2:
				# Round, so it is lightest left of its middle.
				var across := (x + 0.5) / box.size.x
				light = light - 0.62 + 0.36 + 0.42 * sin(PI * clampf(across * 1.05, 0.0, 1.0)) - across * 0.1
			if x == 0:
				light *= 0.55 # the gap to the next one
			elif x == 1 and kind < 2:
				light *= 1.08
			if y == 0:
				light *= 0.66 # in the shadow of the row above
			elif y == 1:
				light *= 0.84
			if from_foot in [0, 1]:
				light *= 1.2 if from_foot == 0 else 1.1 # the light catches its lower edge
			elif from_foot < 0:
				light *= 0.5
			var at := box.position + Vector2i(x, y)
			picture.set_pixel(kind * ROOF_SIZE + at.x % ROOF_SIZE, at.y % ROOF_SIZE, Color(snappedf(clampf(light, 0.0, 1.0), 0.04), number / 255.0, float(at.x >= ROOF_SIZE)))


# --- Floors of rooms ---

const FLOOR := 160


## A square for each of RoomFloors.Kind, side by side. As with roofs these are not
## colors: see houses/building_floor.gdshader for what they hold.
func _save_floors() -> void:
	var picture := Image.create(FLOOR * RoomFloors.Kind.size(), FLOOR, false, Image.FORMAT_RGB8)
	_paint_boards(picture)
	for kind: int in [RoomFloors.Kind.TILES, RoomFloors.Kind.SMALL_TILES]:
		var size := 20 if kind == RoomFloors.Kind.TILES else 8
		for y in FLOOR:
			for x in FLOOR:
				var on := Vector2i(x % size, y % size)
				var tile := (y / size) * (FLOOR / size) + x / size
				var light := 0.63 + (_hash(x, y, 111) - 0.5) * 0.03
				if size == 20:
					# Faint clouds, as in stone, each tile cut from another place.
					light += (_noise(on.x + tile * 13 % 64, on.y + tile * 29 % 64, 9, 112) - 0.5) * 0.14
				if on.x == 0 or on.y == 0:
					light = 0.4 + (_hash(x, y, 113) - 0.5) * 0.08 # grout
				elif on.x == 1 or on.y == 1:
					light += 0.05
				elif on.x == size - 1 or on.y == size - 1:
					light -= 0.05
				elif size == 20 and tile % 23 == 5 and absi(on.x - on.y / 2 - 5) < 1:
					light -= 0.16 # a crack
				_put_numbered(picture, kind, x, y, light, tile * 37 % 256)
	for y in FLOOR:
		for x in FLOOR:
			# Tufts of a few pixels, lit from one side, over worn patches.
			var tuft := _hash(x / 2, (y + x / 2 % 2) / 2, 114)
			var pile := 0.6 + (tuft - 0.5) * 0.16 + (_hash(x, y, 115) - 0.5) * 0.09 + (_noise(x, y, 5, 116, 0, FLOOR) - 0.5) * 0.08
			_put_numbered(picture, RoomFloors.Kind.CARPET, x, y, pile, 0)
			var concrete := 0.6 + (_fbm(x, y, 117, FLOOR) - 0.5) * 0.2 + (_hash(x, y, 118) - 0.5) * 0.06
			concrete -= 0.12 if _hash(x, y, 119) > 0.992 else 0.0
			# Oil and water have left stains.
			concrete -= 0.1 * smoothstep(0.62, 0.8, _noise(x, y, 4, 120, 0, FLOOR))
			_put_numbered(picture, RoomFloors.Kind.CONCRETE, x, y, concrete, 0)
			var plaster := 0.62 + (_hash(x, y, 121) - 0.5) * 0.03 + (_noise(x, y, 40, 122, 0, FLOOR) - 0.5) * 0.06
			_put_numbered(picture, RoomFloors.Kind.PLASTER, x, y, plaster, 0)
	_write(picture, "houses/floors")


## Rows of boards, each of lengths that end at different places, with grain along them.
func _paint_boards(picture: Image) -> void:
	const WIDE := 8
	var rng := RandomNumberGenerator.new()
	rng.seed = 110
	var number := 0
	for row in FLOOR / WIDE:
		var cuts := PackedInt32Array([0])
		while FLOOR - cuts[-1] > 76:
			cuts.append(mini(cuts[-1] + rng.randi_range(34, 76), FLOOR - 34))
		cuts.append(FLOOR)
		var shift := rng.randi_range(0, FLOOR - 1)
		for i in cuts.size() - 1:
			number += 1
			var length := cuts[i + 1] - cuts[i]
			var knot := Vector2i(rng.randi_range(6, length - 7), rng.randi_range(2, WIDE - 2)) if rng.randf() < 0.3 else Vector2i(-99, 0)
			for y in WIDE:
				for x in length:
					# Grain: long streaks, with finer ones between them.
					var light := 0.62 + (_hash(x / 11 + number * 7, y, 123) - 0.5) * 0.12 + (_hash(x / 4 + number * 13, y, 124) - 0.5) * 0.07 + (_hash(x + number * 91, y, 125) - 0.5) * 0.03
					var from_knot := Vector2(x - knot.x, (y - knot.y) * 1.8).length()
					if from_knot < 3.6:
						light -= 0.16 if from_knot < 1.6 else 0.07
					if y == 0 or x == 0:
						light = 0.33 # the gap to the next board
					elif y == 1:
						light += 0.05
					elif (x == 2 or x == length - 2) and y in [2, WIDE - 2]:
						light = 0.4 # nails
					var at := cuts[i] + shift + x
					_put_numbered(picture, RoomFloors.Kind.BOARDS, at % FLOOR, row * WIDE + y, light, number * 37 % 256, at >= FLOOR)


func _put_numbered(picture: Image, kind: int, x: int, y: int, light: float, number: int, wrapped := false) -> void:
	picture.set_pixel(kind * picture.get_height() + x, y, Color(snappedf(clampf(light, 0.0, 1.0), 0.025), number / 255.0, float(wrapped)))


const WALL := 160


## A square of each of WallFinishes.Kind in a row, as numbers for building_walls.gdshader.
func _save_walls() -> void:
	var picture := Image.create(WALL * WallFinishes.Kind.size(), WALL, false, Image.FORMAT_RGB8)
	for y in WALL:
		# Where the boards of a course of siding meet.
		var joint := int(_hash(y / 8, 3, 131) * WALL)
		for x in WALL:
			_put_numbered(picture, WallFinishes.Kind.PAINT, x, y,
					0.62 + (_hash(x, y, 132) - 0.5) * 0.03 + (_noise(x, y, 5, 133, 0, WALL) - 0.5) * 0.05, 0)
			var on := y % 8
			# Each board leans out over the one below, which lies in its shadow.
			var siding: float = [0.4, 0.56, 0.61, 0.62, 0.63, 0.64, 0.65, 0.68][on]
			siding += (_hash(x / 9, y, 134) - 0.5) * 0.04 + (_noise(x, y, 5, 135, 0, WALL) - 0.5) * 0.06
			if x == joint and on > 0:
				siding = 0.45
			elif _hash(x / 3, y / 2, 136) > 0.996:
				siding -= 0.12 # flaked paint
			_put_numbered(picture, WallFinishes.Kind.SIDING, x, y, siding, y / 8 * 37 % 256, x < joint)
			_paint_bricks(picture, WallFinishes.Kind.BRICK, x, y, Vector2i(16, 5))
			_paint_bricks(picture, WallFinishes.Kind.BLOCKS, x, y, Vector2i(32, 16))
			var stucco := 0.62 + (_hash(x / 2, y / 2, 137) - 0.5) * 0.09 + (_hash(x, y, 138) - 0.5) * 0.07
			_put_numbered(picture, WallFinishes.Kind.STUCCO, x, y, stucco + (_noise(x, y, 5, 139, 0, WALL) - 0.5) * 0.12, 0)
	_write(picture, "houses/walls")


## A pixel of rows of bricks or blocks, each row half a brick further along.
func _paint_bricks(picture: Image, kind: int, x: int, y: int, size: Vector2i) -> void:
	var row := y / size.y
	var along := x + (size.x / 2 if row % 2 == 1 else 0)
	var on := Vector2i(along % size.x, y % size.y)
	var brick := along / size.x % (WALL / size.x)
	var light := (0.54 if kind == WallFinishes.Kind.BRICK else 0.6) + (_hash(x, y, 141 + kind) - 0.5) * 0.09
	if on.x == 0 or on.y == 0:
		light = (0.94 if kind == WallFinishes.Kind.BRICK else 0.47) + (_hash(x, y, 142) - 0.5) * 0.08 # mortar
	elif on.y == 1:
		light += 0.06
	elif on.y == size.y - 1 or on.x == size.x - 1:
		light -= 0.06
	# The last one of every other row goes on in the next square.
	_put_numbered(picture, kind, x, y, light, (row * 11 + brick) * 37 % 256, row % 2 == 1 and x < size.x / 2)


# --- Backyards ---

const WOOD := [Color("5d4531"), Color("7a5d42"), Color("94724f"), Color("a98560"), Color("bd9a73")]
const PAINT := [Color("9b9a92"), Color("bdbcb3"), Color("d6d5cc"), Color("e8e7df")]
const STEEL := [Color("565c61"), Color("7b8287"), Color("9aa1a5"), Color("b7bcbe")]
const BLACK := [Color("121314"), Color("1b1d1f"), Color("26292b"), Color("34383a")]
const STONE := [Color("6f6859"), Color("857d6c"), Color("968e7c"), Color("a59d8a")]


## Panels of each kind of fence, the boards of a porch and the stone around pools,
## in the places that YardArt lists.
func _save_yard() -> void:
	var picture := Image.create(YardArt.SHEET.x, YardArt.SHEET.y, false, Image.FORMAT_RGBA8)
	for part: String in YardArt.PLACES:
		var place: Rect2i = YardArt.PLACES[part]
		for y in place.size.y:
			for x in place.size.x:
				picture.set_pixel(place.position.x + x, place.position.y + y, call("_%s" % part, x, y, place.size))
	_write(picture, "yards/yard")


func _shade(palette: Array, light: float, x: int, y: int, grain := 0.35) -> Color:
	return palette[clampi(int((light + (_hash(x, y, 91) - 0.5) * grain) * palette.size()), 0, palette.size() - 1)]


## Tall boards side by side. Some are weathered darker, with a knot here and there.
func _privacy(x: int, y: int, size: Vector2i) -> Color:
	var board := x / 10
	var across := x % 10
	if across == 9:
		return WOOD[0].darkened(0.25)
	var light := 0.45 + _hash(board, 1, 92) * 0.3 + (_hash(x, y / 8, 93) - 0.5) * 0.28
	if across == 0:
		light += 0.15
	if y > size.y - 7:
		light -= 0.25 # damp at the foot
	var knot := Vector2(across - 3 - board % 3, posmod(y + board * 17, 41) - 12)
	if board % 3 != 1 and knot.length() < 2.3:
		light = 0.1 if knot.length() < 1.2 else light - 0.2
	# The rails behind are nailed on.
	if across in [2, 6] and y in [10, size.y - 13]:
		return Color("3d3a38")
	return _shade(WOOD, light, x, y, 0.15)


## The same, but lower.
func _fence(x: int, y: int, size: Vector2i) -> Color:
	return _privacy(x, y, size)


## White pickets. YardArt cuts them to a point, so the paint goes on past their edges.
func _picket(x: int, y: int, size: Vector2i) -> Color:
	var across := mini(x % 10, 6)
	var light := 0.7 + (0.2 if across == 0 else -0.25 if across == 6 else 0.0)
	if y > size.y - 5 or _hash(x, y / 3, 95) > 0.95:
		light -= 0.35 # peeling
	if across == 3 and y in [11, 27]:
		light = 0.1 # nails
	return _shade(PAINT, light, x, y, 0.2)


## Wire in diamonds under a rail.
func _chain(x: int, y: int, size: Vector2i) -> Color:
	if y < 2 or y == size.y - 1:
		return _shade(STEEL, 0.85 if y == 0 else 0.6, x, y)
	if (x + y) % 8 == 0 or posmod(x - y, 8) == 0:
		return _shade(STEEL, 0.5, x, y)
	return Color(0, 0, 0, 0)


## Black wire with upright slats woven through it, some of them slipped down.
func _screen(x: int, y: int, size: Vector2i) -> Color:
	if (x + y) % 8 == 0 or posmod(x - y, 8) == 0:
		return _shade(BLACK, 0.8, x, y)
	var slat := x / 4
	if y < 3 + int(_hash(slat, 5, 105) > 0.85) * 9 or x % 4 == 3 and _hash(x, y, 106) > 0.6:
		return Color(0, 0, 0, 0)
	return _shade(BLACK, 0.3 + _hash(slat, 6, 107) * 0.3, x, y)


func _black_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(BLACK, 0.75, x, y)


func _black_post(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(BLACK, 0.85 if x == 1 else 0.5, x, y)


## A porch's railing: a flat rail on thin posts.
func _railing(x: int, y: int, size: Vector2i) -> Color:
	if y < 4 or y in [size.y - 7, size.y - 6, size.y - 5]:
		return _shade(WOOD, 0.75 if y in [0, size.y - 7] else 0.5, x, y, 0.2)
	if x % 10 < 3 and y < size.y - 7:
		return _shade(WOOD, [0.6, 0.45, 0.25][x % 10], x, y, 0.2)
	return Color(0, 0, 0, 0)


## Boards running along X, each made of lengths that end at different places.
func _boards(x: int, y: int, size: Vector2i) -> Color:
	var board := y / 10
	if y % 10 == 9:
		return WOOD[0].darkened(0.35)
	var joint := int(_hash(board, 2, 96) * size.x)
	if x == joint:
		return WOOD[0]
	var light := 0.42 + _hash(board, int(x > joint), 97) * 0.32 + (_hash(x / 8, y, 98) - 0.5) * 0.25
	if y % 10 == 0:
		light += 0.12
	if absi(x - joint) == 3 and y % 10 in [2, 6]:
		light = 0.05 # nails
	return _shade(WOOD, light, x, y, 0.12)


func _stone(x: int, y: int, size: Vector2i) -> Color:
	if x % 40 == 39:
		return STONE[0].darkened(0.3)
	var light := 0.5 + _hash(x / 40, 3, 99) * 0.2 + (_fbm(x * 0.8, y * 0.8, 100) - 0.5) * 0.6
	return _shade(STONE, light + (0.2 if y == 0 else -0.3 if y == size.y - 1 else 0.0), x, y)


func _stone_side(x: int, y: int, size: Vector2i) -> Color:
	return _stone(x, y, size).darkened(0.15)


## The rails of fences, and the upper sides of all their parts.
func _wood_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(WOOD, 0.68 + (_hash(x / 8, y, 103) - 0.5) * 0.3, x, y, 0.15)


func _picket_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(PAINT, 0.62 if _hash(x / 3, y, 104) > 0.92 else 0.88, x, y, 0.2)


func _steel_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(STEEL, 0.8, x, y, 0.2)


## Posts, lighter down one side.
func _wood_post(x: int, y: int, size: Vector2i) -> Color:
	return _shade(WOOD, 0.55 + (0.2 if x == 0 else 0.0) + (_hash(x, y / 8, 101) - 0.5) * 0.3 - (0.25 if y > size.y - 7 else 0.0), x, y, 0.15)


func _picket_post(x: int, y: int, size: Vector2i) -> Color:
	return _shade(PAINT, 0.7 + (0.2 if x == 0 else 0.0) - (0.35 if y > size.y - 5 or _hash(x, y / 3, 102) > 0.95 else 0.0), x, y, 0.2)


func _steel_post(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(STEEL, 0.85 if x == 1 else 0.55, x, y, 0.25)


func _save(texture_name: String, values: PackedFloat32Array, palette: Array) -> void:
	_write(_draw(values, palette), texture_name)


## Values as pixels, spread over the whole palette. The few lowest and highest do not
## count, or a single bright pixel would leave the rest with only the middle colours.
func _draw(values: PackedFloat32Array, palette: Array) -> Image:
	var sorted := values.duplicate()
	sorted.sort()
	var low := sorted[int(sorted.size() * 0.012)]
	var high := sorted[int(sorted.size() * 0.988)]
	var size := roundi(sqrt(values.size()))
	var image := Image.create(size, size, false, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := (values[y * size + x] - low) / (high - low)
			image.set_pixel(x, y, palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])
	return image


func _write(image: Image, texture_name: String) -> void:
	var path := "res://map/%s.png" % texture_name
	image.save_png(path)
	print("made ", path)
