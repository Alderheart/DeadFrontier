extends SceneTree
## Makes the ground textures in res://textures. Run:
##   tools/godot.sh --script res://tools/make_textures.gd
##
## Each texture is 64 x 64 pixels, drawn as pixel art from a small palette, and
## tiles seamlessly. The ground shader turns each tile one of four ways (picked
## by its place on the map) and dithers neighbouring tiles into each other
## along their edges, which hides the repeat.

const SIZE := 64


func _init() -> void:
	_save("grass", _grass(), [Color("2f4424"), Color("38512a"), Color("415d2f"), Color("4b6a34"), Color("56763b"), Color("638444")])
	_save("asphalt", _asphalt(), [Color("55595d"), Color("5e6266"), Color("676b6e"), Color("707477"), Color("7d8083"), Color("95989a")])
	_save("concrete", _concrete(), [Color("6e6a62"), Color("7a766d"), Color("858178"), Color("8f8b82"), Color("9a968c")])
	quit()


# --- Noise that wraps around the tile ---

func _hash(x: int, y: int, seed_value: int) -> float:
	var h := (x * 374761393 + y * 668265263 + seed_value * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float((h ^ (h >> 16)) & 0xffff) / 65535.0


## Smooth value noise with `cells` lattice cells across the tile, wrapping.
func _noise(x: float, y: float, cells: int, seed_value: int) -> float:
	var fx := x / SIZE * cells
	var fy := y / SIZE * cells
	var x0 := floori(fx)
	var y0 := floori(fy)
	var tx := smoothstep(0.0, 1.0, fx - x0)
	var ty := smoothstep(0.0, 1.0, fy - y0)
	var a := _hash(posmod(x0, cells), posmod(y0, cells), seed_value)
	var b := _hash(posmod(x0 + 1, cells), posmod(y0, cells), seed_value)
	var c := _hash(posmod(x0, cells), posmod(y0 + 1, cells), seed_value)
	var d := _hash(posmod(x0 + 1, cells), posmod(y0 + 1, cells), seed_value)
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
	var path := "res://textures/%s.png" % texture_name
	image.save_png(path)
	print("made ", path)
