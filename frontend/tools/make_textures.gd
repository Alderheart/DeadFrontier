extends SceneTree
## Makes the ground, tree, plant, rug, backyard and roof textures in res://map. Run:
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
	_save_rugs()
	_save_windows()
	_save_roof_tiles()
	_save_yard()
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
## blinds. Some have been smashed or boarded up since.
func _save_windows() -> void:
	var picture := Image.create(int(Windows.PICTURE_SIZE.x), int(Windows.PICTURE_SIZE.y), false, Image.FORMAT_RGB8)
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
	if edge < FRAME:
		return SHADE if edge == FRAME - 1 else WHITE.darkened(0.08 if _hash(at.x, at.y, 81) > 0.85 else 0.0)
	# A wide one has a big pane between two narrow ones; a sash slides up behind its top half.
	var bars: Array[int] = []
	if kind == "wide":
		bars = [size.x / 4, size.x * 3 / 4]
	for bar in bars:
		if absi(at.x - bar) <= 1:
			return WHITE if at.x <= bar else SHADE
	var slides := kind != "wide" or at.x < bars[0] or at.x > bars[1]
	if slides and absi(at.y - size.y / 2) <= 1:
		return WHITE if at.y <= size.y / 2 else SHADE
	if look == "broken":
		return _broken_glass(at, size)
	# Glass: the night sky, with a paler streak across it.
	var glass := Color("33475a").lerp(Color("1f2c3a"), float(at.y) / size.y)
	var streak := posmod(at.x + at.y, 46)
	if look == "blinds":
		glass = Color("8d8876") if at.y % 4 < 3 else Color("4c4a42")
	elif look == "curtains":
		var from_side := mini(at.x, size.x - 1 - at.x)
		if from_side < size.x * (0.3 - 0.08 * float(at.y) / size.y) or at.y < FRAME + 5:
			glass = [Color("8a7f6c"), Color("9d927d"), Color("766c5b")][(from_side / 2) % 3]
	if streak < 7 or streak == 9 or streak == 10:
		glass = glass.lerp(Color("9db4c4"), 0.32)
	# The frame's shadow along the top.
	return glass.darkened(0.35) if at.y < FRAME + 2 else glass


## A dark hole with what is left of the glass around it.
func _broken_glass(at: Vector2i, size: Vector2i) -> Color:
	var off := (Vector2(at) - Vector2(size) * Vector2(0.46, 0.5)) / (Vector2(size) * 0.5)
	var around := off.angle() / TAU + 0.5
	# Eleven points, each reaching in by its own amount.
	var point := around * 11.0
	var reach := lerpf(0.42 + 0.35 * _hash(int(point) % 11, 0, 83), 0.95, absf(fposmod(point, 1.0) - 0.5) * 2.0)
	var far := maxf(absf(off.x), absf(off.y))
	if far < reach:
		return Color("0c0f13")
	return Color("8fa6b5") if far < reach + 0.07 else Color("3f566a")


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

const ROOF_SIZE := 128
## Each kind of roof tile: the least and most pixels from one row to the next, and
## across a tile. In the order of RoofMaker.Cover.
const ROOF_TILES := [[5, 7, 5, 12], [8, 11, 8, 17], [9, 10, 7, 9]]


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
				# A few hang a pixel lower or higher than the rest of their row.
				var slip := 1 if kind < 2 and rng.randf() < 0.22 else 0
				_paint_roof_tile(picture, kind, Rect2i(cuts[i] + shift, rows[row], cuts[i + 1] - cuts[i], rows[row + 1] - rows[row]), number * 37 % 256, slip)
	for y in ROOF_SIZE:
		for x in ROOF_SIZE:
			var light := 0.55 + (_hash(x, y, 95) - 0.5) * 0.22 + (_noise(x / 2.0, y / 2.0, 8, 96) - 0.5) * 0.06
			picture.set_pixel(ROOF_SIZE * ROOF_TILES.size() + x, y, Color(snappedf(light, 0.06), _hash(x, y, 97), 0.0))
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
			var light := 0.62 + (_hash(box.position.x + x, box.position.y + y, 91) - 0.5) * 0.1
			var from_foot := box.size.y - 1 - y - slip
			if kind == 2:
				# Round, so it is lightest left of its middle.
				var across := (x + 0.5) / box.size.x
				light = 0.36 + 0.42 * sin(PI * clampf(across * 1.05, 0.0, 1.0)) - across * 0.1
			if x == 0:
				light *= 0.62 # the gap to the next one
			if y == 0:
				light *= 0.72 # in the shadow of the row above
			if from_foot == 0:
				light *= 1.2 # the light catches its lower edge
			elif from_foot < 0:
				light *= 0.5
			var at := box.position + Vector2i(x, y)
			picture.set_pixel(kind * ROOF_SIZE + at.x % ROOF_SIZE, at.y % ROOF_SIZE, Color(snappedf(clampf(light, 0.0, 1.0), 0.04), number / 255.0, float(at.x >= ROOF_SIZE)))


# --- Backyards ---

const WOOD := [Color("5d4531"), Color("7a5d42"), Color("94724f"), Color("a98560"), Color("bd9a73")]
const PAINT := [Color("9b9a92"), Color("bdbcb3"), Color("d6d5cc"), Color("e8e7df")]
const STEEL := [Color("565c61"), Color("7b8287"), Color("9aa1a5"), Color("b7bcbe")]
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
	var board := x / 8
	if x % 8 == 7:
		return WOOD[0].darkened(0.25)
	# The tops are cut off at the corners.
	if y == 0 and (x % 8 == 0 or x % 8 == 6):
		return Color(0, 0, 0, 0)
	var light := 0.45 + _hash(board, 1, 92) * 0.3 + (_hash(x, y / 5, 93) - 0.5) * 0.3
	if x % 8 == 0:
		light += 0.15
	if y > size.y - 5:
		light -= 0.25 # damp at the foot
	if _hash(board, y / 3, 94) > 0.965 and x % 8 in [2, 3]:
		light = 0.1
	return _shade(WOOD, light, x, y, 0.15)


## White pickets with pointed tops, and two rails behind them.
func _picket(x: int, y: int, size: Vector2i) -> Color:
	var across := x % 8
	var tip: int = [2, 1, 0, 1, 2, 99, 99, 99][across]
	if y >= tip and across < 5:
		var light := 0.7 + (0.2 if across == 0 else -0.25 if across == 4 else 0.0)
		if y > size.y - 4 or _hash(x, y / 2, 95) > 0.95:
			light -= 0.35 # peeling
		return _shade(PAINT, light, x, y, 0.2)
	if y in [8, 9, 10, 21, 22, 23]:
		return _shade(PAINT, 0.25, x, y, 0.2)
	return Color(0, 0, 0, 0)


## Wire in diamonds under a rail.
func _chain(x: int, y: int, size: Vector2i) -> Color:
	if y < 2 or y == size.y - 1:
		return _shade(STEEL, 0.75, x, y)
	if (x + y) % 6 == 0 or posmod(x - y, 6) == 0:
		return _shade(STEEL, 0.5, x, y)
	return Color(0, 0, 0, 0)


## A porch's railing: a flat rail on thin posts.
func _railing(x: int, y: int, size: Vector2i) -> Color:
	if y < 3 or y in [size.y - 5, size.y - 4]:
		return _shade(WOOD, 0.75 if y == 0 else 0.55, x, y, 0.2)
	if x % 8 < 2 and y < size.y - 5:
		return _shade(WOOD, 0.5 if x % 8 == 0 else 0.3, x, y, 0.2)
	return Color(0, 0, 0, 0)


## Boards running along X, each made of lengths that end at different places.
func _boards(x: int, y: int, size: Vector2i) -> Color:
	var board := y / 8
	if y % 8 == 7:
		return WOOD[0].darkened(0.35)
	var joint := int(_hash(board, 2, 96) * size.x)
	if x == joint:
		return WOOD[0]
	var light := 0.42 + _hash(board, int(x > joint), 97) * 0.32 + (_hash(x / 6, y, 98) - 0.5) * 0.25
	if absi(x - joint) == 3 and y % 8 in [1, 5]:
		light = 0.05 # nails
	return _shade(WOOD, light, x, y, 0.12)


func _stone(x: int, y: int, size: Vector2i) -> Color:
	if x % 32 == 31:
		return STONE[0].darkened(0.3)
	var light := 0.5 + _hash(x / 32, 3, 99) * 0.2 + (_fbm(x, y, 100) - 0.5) * 0.6
	return _shade(STONE, light + (0.2 if y == 0 else -0.3 if y == size.y - 1 else 0.0), x, y)


## The tops of fences, seen from above.
func _wood_top(x: int, y: int, _size: Vector2i) -> Color:
	return WOOD[0].darkened(0.25) if x % 8 == 7 else _shade(WOOD, 0.8, x, y, 0.2)


func _picket_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(PAINT, 0.95, x, y, 0.1) if x % 8 < 5 else _shade(PAINT, 0.3, x, y, 0.1) if y > 1 else Color(0, 0, 0, 0)


func _steel_top(x: int, y: int, _size: Vector2i) -> Color:
	return _shade(STEEL, 0.8, x, y, 0.2)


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
