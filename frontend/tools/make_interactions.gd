extends SceneTree
## Makes the pixel art of the interaction menu in res://interactions. Run:
##   tools/godot.sh --script res://tools/make_interactions.gd
##
## The game draws each pixel InteractionMenu.PIXEL units wide. Shapes have flat edges
## and light from the top left, like the rest of the screen's art.

const OUTLINE := Color("14161a")
const PALE := Color("ece7d8")
const RED := Color("e0483f")
## Each from dark to light.
const STEEL: Array[Color] = [Color("2b2f34"), Color("3a3f45"), Color("4b5157"), Color("5f666c"), Color("7c8388"), Color("a4aaab")]
const BRASS: Array[Color] = [Color("5a3d1c"), Color("7a5526"), Color("98702f"), Color("b58a3e"), Color("d0a855"), Color("e8cc82")]
const BRONZE: Array[Color] = [Color("38291c"), Color("4a3726"), Color("5a4430"), Color("6b523a"), Color("7f6448"), Color("967a5a")]
const PLASTIC: Array[Color] = [Color("17191c"), Color("1e2125"), Color("26292e"), Color("2f3338"), Color("3c4147"), Color("50565d")]
const LETTERS := {
	"A": [".#.", "#.#", "###", "#.#", "#.#"], "F": ["###", "#..", "##.", "#..", "#.."],
	"N": ["#..#", "##.#", "#.##", "#..#", "#..#"], "O": ["###", "#.#", "#.#", "#.#", "###"],
	"R": ["##.", "#.#", "##.", "#.#", "#.#"], "S": ["###", "#..", "###", "..#", "###"], "T": ["###", ".#.", ".#.", ".#.", ".#."],
}


func _init() -> void:
	_save("panel", _panel())
	_save("lock_face", _disc(92, STEEL, 6.0, 0.45))
	var plug := _disc(54, BRASS, 3.0, 0.55)
	# The keyway, with a ward sticking in from either side.
	for y in range(9, 46):
		var wide := 7 if y < 22 else 5
		var middle := 27 + (2 if y > 28 and y < 36 else 0) - (1 if y > 18 and y < 24 else 0)
		for x in range(middle - wide / 2 - 1, middle + wide / 2 + 2):
			var edge := x == middle - wide / 2 - 1 or x == middle + wide / 2 + 1 or y == 9 or y == 45
			plug.set_pixel(x, y, BRASS[0] if edge else OUTLINE)
	_save("lock_plug", plug)
	_save("lock_wrench", _wrench())
	_save("lock_body", _lock_body())
	_save("ignition", _ignition())
	var barrel := _disc(50, STEEL, 3.0, 0.6)
	barrel.fill_rect(Rect2i(21, 9, 8, 32), STEEL[1])
	barrel.fill_rect(Rect2i(22, 10, 6, 30), OUTLINE)
	_save("ignition_barrel", barrel)
	_save("car_key", _car_key())
	_save("car_key_in", _car_key_in())
	quit()


func _save(title: String, image: Image) -> void:
	image.save_png("res://interactions/%s.png" % title)


func _new(width: int, height: int) -> Image:
	return Image.create(width, height, false, Image.FORMAT_RGBA8)


func _grit(x: int, y: int) -> float:
	return float(hash(Vector2i(x, y)) % 1000) / 1000.0


func _tone(tones: Array[Color], shade: float) -> Color:
	return tones[clampi(int(shade * tones.size()), 0, tones.size() - 1)]


## A disc of sixteen flat sides: a slanted rim around a worn, flat top.
func _disc(width: int, tones: Array[Color], rim: float, top: float) -> Image:
	var image := _new(width, width)
	for y in width:
		for x in width:
			var at := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * width / 2.0
			var side := snappedf(at.angle(), TAU / 16.0)
			var inward := width / 2.0 - at.dot(Vector2.from_angle(side))
			if inward < 0.0:
				continue
			var light := Vector2.from_angle(side).dot(Vector2(-1, -1).normalized()) * 0.5 + 0.5
			var grit := _grit(x + width, y)
			if inward < 1.0:
				image.set_pixel(x, y, OUTLINE)
			elif inward < rim + 1.0:
				image.set_pixel(x, y, _tone(tones, 0.15 + light * 0.8 + (grit - 0.5) * 0.12))
			elif inward < rim + 2.0:
				image.set_pixel(x, y, _tone(tones, 0.1))
			else:
				# Fine turning marks from the lathe.
				var ring := 0.06 if int(inward) % 5 == 0 else 0.0
				image.set_pixel(x, y, _tone(tones, top - ring + (0.17 if grit > 0.94 else 0.0) - (0.17 if grit < 0.06 else 0.0)))
	return image


## A plate with slanted corners, a rim and a dark floor.
func _panel() -> Image:
	var extent := Vector2i(Interaction.SIZE)
	var image := _new(extent.x, extent.y)
	for y in extent.y:
		for x in extent.x:
			var far := extent - Vector2i.ONE - Vector2i(x, y)
			var side := mini(mini(x, far.x), mini(y, far.y))
			var inward := mini(side, mini(x, far.x) + mini(y, far.y) - 7)
			var grit := _grit(x, y + 700)
			if inward < 0:
				continue
			if inward == 0 or inward == 5:
				image.set_pixel(x, y, OUTLINE)
			elif inward < 5:
				var lit := y < 6 or x < 6
				image.set_pixel(x, y, _tone(STEEL, (0.6 if lit else 0.35) + (grit - 0.5) * 0.25))
			else:
				image.set_pixel(x, y, Color(PLASTIC[2] if grit < 0.9 else PLASTIC[3], 0.94))
	return image


func _wrench() -> Image:
	var image := _new(66, 9)
	for x in range(0, 66):
		for y in range(2, 7):
			var edge := y == 2 or y == 6 or x == 0 or x == 65
			image.set_pixel(x, y, OUTLINE if edge else STEEL[[5, 4, 3][y - 3]])
	# A grip at the end the thumb pushes.
	for x in range(0, 18):
		for y in 9:
			var edge := y == 0 or y == 8 or x == 0 or x == 17
			var color := RED.darkened(0.12) if x % 4 != 2 else RED.darkened(0.45)
			image.set_pixel(x, y, OUTLINE if edge else color.lightened(0.2) if y == 1 else color.darkened(0.25) if y == 7 else color)
	return image


## The cut through the lock: the housing above the shear line and the plug below,
## with the keyway along its bottom. The game draws the pins and their holes.
func _lock_body() -> Image:
	var image := _new(186, 146)
	var line := int(LockPicking.LINE_Y - LockPicking.BODY_AT.y)
	var keyway := int(LockPicking.REST_Y - LockPicking.BODY_AT.y) - 2
	for y in 146:
		for x in 186:
			var side := mini(mini(x, 185 - x), mini(y, 145 - y))
			var grit := _grit(x + 900, y)
			var slant := mini(x, 185 - x) + mini(y, 145 - y)
			if slant < 4:
				continue
			var tones := BRONZE if y < line or y > 136 else BRASS
			var shade := 0.45 + (0.17 if grit > 0.93 else 0.0) - (0.17 if grit < 0.07 else 0.0)
			if x < 4 or y < 4 or y == line + 1:
				shade = 0.8
			elif x > 181 or y > 141 or y == line - 1:
				shade = 0.2
			image.set_pixel(x, y, OUTLINE if side == 0 or slant == 4 or y == line else _tone(tones, shade))
	for y in range(keyway, keyway + 26):
		for x in range(0, 178):
			var edge := y == keyway or y == keyway + 25 or x == 177
			image.set_pixel(x, y, OUTLINE if not edge else BRASS[0])
	return image


## A bezel in the dashboard with the three places a key turns to.
func _ignition() -> Image:
	var image := _disc(104, PLASTIC, 5.0, 0.5)
	var middle := Vector2(52, 52)
	var inner := _disc(60, STEEL, 4.0, 0.2)
	image.blend_rect(inner, Rect2i(0, 0, 60, 60), Vector2i(22, 22))
	for mark: Array in [["OFF", 0.0, PALE], ["ON", CarKey.ON, PALE], ["START", CarKey.START, RED]]:
		var way := Vector2.UP.rotated(mark[1])
		for i in 4:
			var spot := Vector2i(middle + way * (32.0 + i))
			image.fill_rect(Rect2i(spot, Vector2i(2, 2)), mark[2])
		# Beside its mark; the longest word goes below, where there is room for it.
		var at: Vector2i = { "OFF": Vector2i(52, 11), "ON": Vector2i(89, 28), "START": Vector2i(84, 69) }[mark[0]]
		_write(image, mark[0], at, mark[2])
	return image


## Writes with the middle of the words at a point.
func _write(image: Image, words: String, at: Vector2i, color: Color) -> void:
	var width := -1
	for letter in words:
		width += LETTERS[letter][0].length() + 1
	var left := at.x - width / 2
	for letter in words:
		var rows: Array = LETTERS[letter]
		for y in 5:
			for x: int in rows[y].length():
				if rows[y][x] == "#":
					image.set_pixel(left + x, at.y - 2 + y, color)
		left += rows[0].length() + 1


## Lying flat, with the blade up: a black grip with a steel ring.
func _car_key() -> Image:
	var image := _new(36, 68)
	var grip := PackedVector2Array([Vector2(10, 30), Vector2(26, 30), Vector2(33, 37), Vector2(33, 54), Vector2(26, 63), Vector2(10, 63), Vector2(3, 54), Vector2(3, 37)])
	var cuts := [0, 0, 1, 2, 3, 3, 2, 1, 0, 1, 2, 3, 2, 1, 1, 2, 3, 3, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	for y in range(1, 32):
		var cut: int = cuts[clampi(y - 3, 0, cuts.size() - 1)]
		var slope := maxi(3 - y, 0)
		for x in range(13 + slope, 23 - maxi(cut, slope)):
			var tone := 4 if x < 16 else 2 if x in [17, 18] else 5 if x == 19 else 3
			image.set_pixel(x, y, STEEL[tone])
	for y in 68:
		for x in 36:
			var at := Vector2(x + 0.5, y + 0.5)
			if not Geometry2D.is_point_in_polygon(at, grip) or at.distance_to(Vector2(18, 56)) < 3.4:
				continue
			var light := at - Vector2(18, 46.5)
			var shade := 0.5 - light.dot(Vector2(1, 1)) * 0.012 + (_grit(x, y) - 0.5) * 0.12
			image.set_pixel(x, y, _tone(PLASTIC, shade))
	# A plain badge on the grip.
	image.fill_rect(Rect2i(13, 38, 10, 7), PLASTIC[0])
	image.fill_rect(Rect2i(14, 39, 8, 5), RED.darkened(0.2))
	image.fill_rect(Rect2i(14, 39, 8, 1), RED.lightened(0.2))
	_outline(image)
	return image


## The same key seen from behind, once it is in the slot: only the edge of the grip.
func _car_key_in() -> Image:
	var image := _new(14, 44)
	for y in range(1, 43):
		for x in range(1, 13):
			if mini(x, 13 - x) + mini(y, 43 - y) < 5:
				continue
			var shade := 0.95 if x < 4 else 0.3 if x > 9 else 0.65
			image.set_pixel(x, y, _tone(PLASTIC, shade + (_grit(x, y) - 0.5) * 0.12))
	image.fill_rect(Rect2i(6, 5, 2, 7), PALE) # shows which way it points
	_outline(image)
	return image


## A dark edge around whatever has been drawn.
func _outline(image: Image) -> void:
	var before: Image = image.duplicate()
	for y in image.get_height():
		for x in image.get_width():
			if before.get_pixel(x, y).a > 0.0:
				continue
			for way: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				var by := Vector2i(x, y) + way
				if Rect2i(Vector2i.ZERO, image.get_size()).has_point(by) and before.get_pixelv(by).a > 0.0:
					image.set_pixel(x, y, OUTLINE)
