extends SceneTree
## Makes the ground textures in res://map. Run:
##   tools/godot.sh --script res://tools/make_textures.gd
##
## Each texture is 64 x 64 pixels, drawn as pixel art from a small palette, and
## tiles seamlessly. The ground shader turns each tile one of four ways (picked
## by its place on the map) and dithers neighbouring tiles into each other
## along their edges, which hides the repeat.

const SIZE := 64


func _init() -> void:
	_save("ground/grass", _grass(), [Color("2f4424"), Color("38512a"), Color("415d2f"), Color("4b6a34"), Color("56763b"), Color("638444")])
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

func _grass() -> PackedFloat32Array:
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in SIZE:
		for x in SIZE:
			var v := _fbm(x, y, 11) * 0.75
			# Blades: short light and dark flecks.
			var fleck := _hash(x, y, 12)
			if fleck > 0.86:
				v += 0.3
			elif fleck < 0.1:
				v -= 0.22
			if _hash(x, posmod(y + 1, SIZE), 12) > 0.9:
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


# --- Drawing it ---

func _save(texture_name: String, values: PackedFloat32Array, palette: Array) -> void:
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
	var path := "res://map/%s.png" % texture_name
	image.save_png(path)
	print("made ", path)
