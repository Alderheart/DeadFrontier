extends SceneTree
## Makes the ground, tree and plant textures in res://map. Run:
##   tools/godot.sh --script res://tools/make_textures.gd
##
## Each texture is 64 x 64 pixels, drawn as pixel art from a small palette, and
## tiles seamlessly. Grass has several such tiles in one picture. The ground shader turns each tile one of four ways (picked
## by its place on the map) and dithers neighbouring tiles into each other
## along their edges, which hides the repeat.

const SIZE := 64


func _init() -> void:
	_save_grass([Color("2f4424"), Color("38512a"), Color("415d2f"), Color("4b6a34"), Color("56763b"), Color("638444")])
	_save_plants()
	_save("ground/asphalt", _asphalt(), [Color("55595d"), Color("5e6266"), Color("676b6e"), Color("707477"), Color("7d8083"), Color("95989a")])
	_save("ground/concrete", _concrete(), [Color("6e6a62"), Color("7a766d"), Color("858178"), Color("8f8b82"), Color("9a968c")])
	_save("ground/sidewalk", _sidewalk(), [Color("4a4842"), Color("6e6a62"), Color("7a766d"), Color("858178"), Color("8f8b82"), Color("9a968c"), Color("a5a197")])
	_save("trees/leaves", _leaves(), [Color("1c2a16"), Color("2c4222"), Color("3b5a2c"), Color("4c7036"), Color("5e8540"), Color("7a9e52")])
	_save("trees/bark", _bark(), [Color("2a2018"), Color("3a2c20"), Color("4a3a2c"), Color("5a4734"), Color("6b573f")])
	quit()


# --- Noise that wraps around the tile ---

func _hash(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Smooth value noise with `cells` lattice cells across the tile, wrapping.
func _noise(x: float, y: float, cells: int, seed_value: int, cells_down := 0) -> float:
	var rows := cells if cells_down == 0 else cells_down
	var fx := x / SIZE * cells
	var fy := y / SIZE * rows
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := smoothstep(0.0, 1.0, fx - x0)
	var ty := smoothstep(0.0, 1.0, fy - y0)
	var a := _hash(posmod(x0, cells), posmod(y0, rows), seed_value)
	var b := _hash(posmod(x0 + 1, cells), posmod(y0, rows), seed_value)
	var c := _hash(posmod(x0, cells), posmod(y0 + 1, rows), seed_value)
	var d := _hash(posmod(x0 + 1, cells), posmod(y0 + 1, rows), seed_value)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)


func _fbm(x: float, y: float, seed_value: int) -> float:
	return _noise(x, y, 4, seed_value) * 0.35 + _noise(x, y, 8, seed_value + 1) * 0.35 + _noise(x, y, 16, seed_value + 2) * 0.3


# --- The textures, as values from 0 to 1 per pixel ---

func _grass(seed_value: int) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := _fbm(x, y, seed_value) * 0.75
			# Blades: short light and dark flecks.
			var fleck := _hash(x, y, seed_value + 1)
			if fleck > 0.86:
				v += 0.3
			elif fleck < 0.1:
				v -= 0.22
			if _hash(x, posmod(y + 1, SIZE), seed_value + 1) > 0.9:
				v += 0.15 # blades are two pixels tall
			values[y * SIZE + x] = v
	return values


func _asphalt() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := 0.25 + _fbm(x, y, 21) * 0.45
			var stone := _hash(x, y, 22)
			if stone > 0.93:
				v += 0.4 # light gravel
			elif stone < 0.07:
				v -= 0.25
			values[y * SIZE + x] = v
	return values


func _concrete() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := 0.35 + _fbm(x, y, 31) * 0.4 + (_hash(x, y, 32) - 0.5) * 0.18
			# Slab joints, two slabs to a tile each way.
			if x % (SIZE / 2) == 0 or y % (SIZE / 2) == 0:
				v = 0.05
			values[y * SIZE + x] = v
	return values


## One sidewalk slab, with the joint to the next slab along its top and
## bottom rows and worn edges down each side. The sidewalk shader lays
## one slab across the path's width and repeats it along the path.
func _sidewalk() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := 0.45 + _fbm(x, y, 41) * 0.3 + (_hash(x, y, 42) - 0.5) * 0.12
			# Brushed finish: faint streaks across the slab.
			v += (_hash(0, y, 43) - 0.5) * 0.08
			if y == 0 or y == SIZE - 1:
				v = 0.0 # the joint between slabs
			elif y == 1 or y == SIZE - 2:
				v -= 0.12
			if x <= 1 or x >= SIZE - 2:
				v -= 0.1 # the worn edges
			values[y * SIZE + x] = v
	return values


## Clumps of leaves: light tops, dark gaps between them.
func _leaves() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var clump := _noise(x, y, 8, 51) * 0.6 + _noise(x, y, 16, 52) * 0.4
			# Lit from above, so each clump is lighter at its top.
			var lit := clump - _noise(x, posmod(y + 2, SIZE), 8, 51) * 0.35
			var v := clump * 0.7 + lit * 0.4
			var fleck := _hash(x, y, 53)
			if fleck > 0.9:
				v += 0.2
			elif fleck < 0.08:
				v -= 0.25
			values[y * SIZE + x] = v
	return values


## Bark: ridges running up the trunk, with darker cracks between them.
func _bark() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var ridge := _noise(x, y, 16, 61, 2)
			var v := ridge * 0.7 + _noise(x, y, 8, 62) * 0.3 + (_hash(x, y, 63) - 0.5) * 0.15
			if ridge < 0.3:
				v -= 0.2
			values[y * SIZE + x] = v
	return values


# --- Grass tiles ---

## Grass comes in several tiles side by side in one picture. They share their
## edges' look, since neighbours are dithered into each other there, so anything
## that stands out keeps to the middle. The shader uses the first ones most.
const GRASS_TILES := Vector2i(4, 2)


func _save_grass(palette: Array) -> void:
	var sheet := Image.create(SIZE * GRASS_TILES.x, SIZE * GRASS_TILES.y, false, Image.FORMAT_RGB8)
	var painters: Array[Callable] = [_leave_plain, _leave_plain, _paint_long_blades, _leave_plain, _paint_clover, _paint_dry, _paint_leaves, _paint_earth]
	for i in painters.size():
		var tile := _draw(_grass(11 + i * 100), palette)
		painters[i].call(tile, 500 + i)
		sheet.blit_rect(tile, Rect2i(0, 0, SIZE, SIZE), Vector2i(i % GRASS_TILES.x, i / GRASS_TILES.x) * SIZE)
	_write(sheet, "ground/grass")


func _leave_plain(_tile: Image, _seed_value: int) -> void:
	pass


## How strongly a tile's own marks show at a pixel: blobs that fade out towards
## the edges, from 0 to 1.
func _patch(x: int, y: int, seed_value: int) -> float:
	var from_middle := Vector2(x - SIZE / 2.0, y - SIZE / 2.0).length() / (SIZE / 2.0)
	return clampf(_noise(x, y, 5, seed_value) * 0.7 + _noise(x, y, 12, seed_value + 1) * 0.5 - smoothstep(0.35, 0.95, from_middle) * 0.8, 0.0, 1.0)


## Fans of longer blades, lit at the tips.
func _paint_long_blades(tile: Image, seed_value: int) -> void:
	for i in 26:
		var x := int(_hash(i, 1, seed_value) * SIZE)
		var y := int(_hash(i, 2, seed_value) * SIZE)
		for blade: Vector2i in [Vector2i(-1, 3), Vector2i(0, 4), Vector2i(1, 3)]:
			for step in blade.y:
				var at := Vector2i(posmod(x + blade.x * step / 2 + blade.x, SIZE), posmod(y - step, SIZE))
				tile.set_pixelv(at, [Color("2f4424"), Color("415d2f"), Color("56763b"), Color("6f9149")][step])


## Clover: small round leaves close together, and a few white heads.
func _paint_clover(tile: Image, seed_value: int) -> void:
	for y in range(0, SIZE, 3):
		for x in range(0, SIZE, 3):
			if _patch(x, y, seed_value) < 0.3 or _hash(x, y, seed_value + 2) < 0.25:
				continue
			var at := Vector2i(x + int(_hash(x, y, seed_value + 3) * 2), y + int(_hash(x, y, seed_value + 4) * 2))
			var light := _hash(x, y, seed_value + 5) > 0.5
			for leaf: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				_dot(tile, at + leaf, Color("5b8a45") if light else Color("48753a"))
			_dot(tile, at + Vector2i(1, 1), Color("2c4425"))
			if _hash(x, y, seed_value + 6) > 0.95:
				_dot(tile, at, Color("c9cdb4"))


## Grass gone to straw.
func _paint_dry(tile: Image, seed_value: int) -> void:
	for y in SIZE:
		for x in SIZE:
			if _patch(x, y, seed_value) * 1.3 - 0.25 > _hash(x, y / 2, seed_value + 2):
				var light := tile.get_pixel(x, y).get_luminance()
				tile.set_pixel(x, y, Color("57522c") if light < 0.3 else Color("676034") if light < 0.38 else Color("787040"))


## Fallen leaves, two or three pixels each, thinly strewn.
func _paint_leaves(tile: Image, seed_value: int) -> void:
	for i in 34:
		var at := Vector2i(int(_hash(i, 1, seed_value) * SIZE), int(_hash(i, 2, seed_value) * SIZE))
		var color: Color = [Color("7a5a30"), Color("8a6a35"), Color("6b4428"), Color("94793f")][i % 4]
		_dot(tile, at, color)
		_dot(tile, at + (Vector2i(1, 0) if i % 3 else Vector2i(0, 1)), color.darkened(0.15))
		if i % 2:
			_dot(tile, at + Vector2i(1, 1), color.darkened(0.3))


## A worn spot where the earth shows, with a few small stones.
func _paint_earth(tile: Image, seed_value: int) -> void:
	for y in SIZE:
		for x in SIZE:
			var bare := _patch(x, y, seed_value) + (_hash(x, y, seed_value + 2) - 0.5) * 0.22
			if bare > 0.42:
				var shade := int((_fbm(x, y, seed_value + 3) + (_hash(x, y, seed_value + 6) - 0.5) * 0.35) * 5.0)
				tile.set_pixel(x, y, [Color("40362a"), Color("4a3f30"), Color("554837"), Color("5f523f"), Color("6b5d48")][clampi(shade, 0, 4)])
				if _hash(x, y, seed_value + 7) > 0.985:
					_dot(tile, Vector2i(x, y), Color("85807a"))


func _dot(image: Image, at: Vector2i, color: Color) -> void:
	image.set_pixel(posmod(at.x, image.get_width()), posmod(at.y, image.get_height()), color)


# --- Tufts and flowers ---

## One small picture for each tuft or flower, standing on its bottom row. Rows
## are short tufts, tall tufts, and flowers twice; PlantBed lists the same.
const PLANT_SIZE := 16
const PLANTS := Vector2i(8, 4)
const BLADES := [Color("2f4424"), Color("3d592c"), Color("4b6a34"), Color("5d7f40"), Color("75984f")]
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
					_draw_tuft(picture, rng, rng.randi_range(7, 9), 5, 8, 3.6)
				1:
					_draw_tuft(picture, rng, rng.randi_range(8, 11), 9, 14, 4.2)
				_:
					_draw_tuft(picture, rng, 5, 3, 5, 4.0)
					_draw_flowers(picture, rng, FLOWERS[column])
			sheet.blit_rect(picture, Rect2i(0, 0, PLANT_SIZE, PLANT_SIZE), Vector2i(column, row) * PLANT_SIZE)
	_write(sheet, "plants/plants")


## Blades fanning out from the foot, dark there and light at the tips.
func _draw_tuft(picture: Image, rng: RandomNumberGenerator, blades: int, low: int, high: int, spread: float) -> void:
	for i in blades:
		var lean := lerpf(-1.0, 1.0, (i + 0.5) / blades) + rng.randf_range(-0.12, 0.12)
		var length := rng.randi_range(low, high) - int(absf(lean) * low * 0.4)
		var lit := rng.randi_range(-1, 0)
		var last := PLANT_SIZE / 2
		for step in length:
			var up := float(step) / maxf(length - 1, 1)
			var x := PLANT_SIZE / 2.0 + lean * (1.8 + up * up * spread)
			var column := clampi(int(x), 0, PLANT_SIZE - 1)
			if step == 0:
				last = column
			# A blade that bends more than a pixel at once is joined up along the row.
			for part in range(mini(last + 1, column), maxi(last - 1, column) + 1):
				picture.set_pixel(part, PLANT_SIZE - 1 - step, BLADES[clampi(int(up * BLADES.size()) + lit, 0, BLADES.size() - 1)])
			last = column


func _draw_flowers(picture: Image, rng: RandomNumberGenerator, flower: Array) -> void:
	var places := [3, 8, 12] if rng.randf() < 0.6 else [5, 11]
	for x: int in places:
		var top := rng.randi_range(3, 8)
		for y in range(top, PLANT_SIZE):
			picture.set_pixel(clampi(int(lerpf(x, 8, float(y - top) / (PLANT_SIZE - top))), 0, PLANT_SIZE - 1), y, BLADES[1 + int(y < 10)])
		var parts := {}
		match flower[0]:
			"star":
				parts = { Vector2i(0, -1): 1, Vector2i(-1, 0): 1, Vector2i(1, 0): 1, Vector2i(0, 1): 2, Vector2i(0, 0): 3 }
			"round":
				parts = { Vector2i(-1, -1): 1, Vector2i(0, -1): 1, Vector2i(1, -1): 1, Vector2i(-1, 0): 1, Vector2i(1, 0): 2, Vector2i(0, 1): 2, Vector2i(0, 0): 3 }
			"spike":
				parts = { Vector2i(0, -2): 3, Vector2i(0, -1): 1, Vector2i(1, 0): 2, Vector2i(0, 0): 1, Vector2i(-1, 1): 1, Vector2i(0, 1): 2, Vector2i(1, 2): 2, Vector2i(0, 2): 1 }
		for part: Vector2i in parts:
			picture.set_pixelv(Vector2i(x, top) + part, flower[parts[part]])


# --- Drawing it ---

func _save(texture_name: String, values: PackedFloat32Array, palette: Array) -> void:
	_write(_draw(values, palette), texture_name)


## Values as pixels, spread over the whole palette.
func _draw(values: PackedFloat32Array, palette: Array) -> Image:
	var low := INF
	var high := -INF
	var final := PackedFloat32Array()
	final.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := values[y * SIZE + x]
			final[y * SIZE + x] = v
			low = minf(low, v)
			high = maxf(high, v)
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var v := (final[y * SIZE + x] - low) / (high - low)
			image.set_pixel(x, y, palette[clampi(int(v * palette.size()), 0, palette.size() - 1)])
	return image


func _write(image: Image, texture_name: String) -> void:
	var path := "res://map/%s.png" % texture_name
	image.save_png(path)
	print("made ", path)
