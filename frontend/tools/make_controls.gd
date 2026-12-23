extends SceneTree
## Makes the pixel art for the touch controls, gear button, hotbar, inventory, minimap and the player's bars in res://ui. Run:
##   tools/godot.sh --script res://tools/make_controls.gd
##
## The game draws each pixel TouchControls.PIXEL units wide. The plates are
## see-through, so the street shows behind them. Icons stay solid with a dark
## outline, to be read on grass, asphalt and pale concrete alike.

const OUTLINE := Color("14161a")
const ICON := Color("ece7d8")
const RED := Color("e0483f") # as the health bar
const YELLOW := Color("f0b93c") # as the energy bar
## Worn steel, dark to light.
const STEEL: Array[Color] = [Color("2b2f34"), Color("3a3f45"), Color("4b5157"), Color("5f666c"), Color("7c8388"), Color("a4aaab")]

const RUNNER: Array[String] = [
	"..........###.....",
	"..........####....",
	"..........####....",
	"...........##.....",
	".....#####........",
	"....########......",
	"...##.#####.##....",
	"...##.####..###...",
	"..##..####...###..",
	"......####....##..",
	".....#####........",
	".....######.......",
	"....###.####......",
	"....###...###.....",
	"...###.....##.....",
	"..###......##.....",
	"####.......##.....",
	"###........###....",
	"............##....",
]

## The icons of the bars at the top of the screen.
const HEART: Array[String] = [
	".##...##.",
	"####.####",
	"#########",
	"#########",
	".#######.",
	"..#####..",
	"...###...",
	"....#....",
]
const BOLT: Array[String] = [
	"....####.",
	"...####..",
	"..####...",
	".#######.",
	"...####..",
	"...###...",
	"..##.....",
	"..#......",
]
const DROP: Array[String] = [
	"....#....",
	"....#....",
	"...###...",
	"..#####..",
	".#######.",
	".#######.",
	".#######.",
	"..#####..",
]
const MEAT: Array[String] = [
	"...####..",
	"..######.",
	"..######.",
	"..######.",
	"..#####..",
	"...###...",
	".........",
	".........",
	".........",
]
## The bone sticking out of the meat, stamped in the same place.
const BONE: Array[String] = [
	".........",
	".........",
	".........",
	".........",
	".........",
	"..#......",
	".##......",
	"###......",
	".##......",
]

## The left half of the bag; the right half mirrors it.
## o outline, l light, m middle, d dark, s strap, b buckle.
const BACKPACK: Array[String] = [
	".........oooo",
	"........ossss",
	"........osooo",
	"........oso..",
	"......ooooooo",
	"....oolllllll",
	"...ollmmmmmmm",
	"..olmmmmmmmmm",
	"..olmmmmmmmmm",
	"..olmmmmmmmmm",
	"..olmmmmmmmmm",
	"..olmmmmmmmmm",
	"..ommmmmmmmmm",
	"..omdddddddss",
	"...ooooooooss",
	"..olmmmmmmobb",
	"oooommmmmmobs",
	"odoommmmmmobb",
	"omooddddddoss",
	"omooooooooooo",
	"omoolllllllll",
	"omoommmmmmmmm",
	"omoommmmmmmmm",
	"omoommmmmmmmm",
	"omoommmmmmmmm",
	"odooddddddddd",
	"ooooooooooooo",
	"..odddddddddd",
	"...oooooooooo",
]
const LETTERS := {
	"N": ["#...#", "##..#", "#.#.#", "#..##", "#...#"],
	"E": ["#####", "#....", "####.", "#....", "#####"],
	"S": [".####", "#....", ".###.", "....#", "####."],
	"W": ["#...#", "#...#", "#.#.#", "##.##", "#...#"],
}
const WATER := Color("4fa8e8") # as the thirst bar
const BLUE := Color("59b2ff")
## As the hunger bar.
const BROWN := Color("c47a45")
## The parts of the minimap's arrow furthest from the light.
const BLUE_SHADE := Color("2f74c4")


func _init() -> void:
	var base := _canvas(74)
	_plate(base, 0.3)
	_save("stick_base", base)

	var move := _canvas(34)
	_knob(move)
	for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_paint(move, ICON, func(at: Vector2) -> bool:
			var along := at.dot(way)
			return along > 6.0 and absf(at.dot(way.orthogonal())) < (12.0 - along) * 0.85)
	_outline(move, [ICON])
	_save("stick_move", move)

	# The aim stick has two tiers: a plain floor to aim in, and a band round it
	# where it fires. Pushed that far, the band and the crosshair light up.
	for firing: bool in [false, true]:
		var suffix := "_firing" if firing else ""
		var ring := _canvas(98)
		_plate(ring, 0.3)
		_fire_band(ring, firing)
		_save("stick_aim_base" + suffix, ring)

		var aim := _canvas(45)
		_knob(aim)
		var sight := RED if firing else ICON
		_paint(aim, sight, func(at: Vector2) -> bool:
			var circle := absf(at.length() - 8.5) < 1.0
			var tick := minf(absf(at.x), absf(at.y)) < 1.0 and at.length() > 5.0 and at.length() < 15.0
			return circle or tick)
		var dot := ICON if firing else RED
		_paint(aim, dot, func(at: Vector2) -> bool: return at.length() < 2.0)
		_outline(aim, [ICON, RED])
		_save("stick_aim" + suffix, aim)

	var sprint := _canvas(40)
	_knob(sprint)
	_stamp(sprint, RUNNER, YELLOW)
	_outline(sprint, [YELLOW])
	_save("sprint", sprint)

	var gear := _canvas(24)
	_knob(gear)
	_paint(gear, ICON, func(at: Vector2) -> bool:
		# Eight teeth round a ring with a hole in it.
		var tooth := absf(wrapf(at.angle(), -PI / 8.0, PI / 8.0)) * at.length() < 1.6
		return at.length() > 2.6 and at.length() < (8.6 if tooth else 6.4))
	_outline(gear, [ICON])
	_save("gear", gear)

	for vital: Array in [["health", HEART, RED], ["energy", BOLT, YELLOW], ["thirst", DROP, WATER], ["hunger", MEAT, BROWN]]:
		var icon := _canvas(11)
		_stamp(icon, vital[1], vital[2])
		if vital[0] == "hunger":
			_stamp(icon, BONE, ICON)
		_outline(icon, [vital[2], ICON])
		_save("vital_" + vital[0], icon)

	for chosen: bool in [false, true]:
		var suffix := "_chosen" if chosen else ""
		_save("slot_weapon" + suffix, _slot(Vector2i(48, 23), chosen))
		_save("slot_item" + suffix, _slot(Vector2i(23, 23), chosen))
	_save("bag", _backpack())
	_save("inventory_panel", _panel())
	var cross := _canvas(15)
	_paint(cross, ICON, func(at: Vector2) -> bool:
		return absf(absf(at.x) - absf(at.y)) < 1.1 and maxf(absf(at.x), absf(at.y)) < 5.0)
	_outline(cross, [ICON])
	_save("close", cross)

	_save("minimap_frame", _minimap_frame())
	_save("minimap_player", _minimap_arrows())
	for blip: Array in [["minimap_zombie_idle", Color("8cd973")], ["minimap_zombie_awake", Color("ff4d40")]]:
		var dot := _canvas(5)
		dot.fill_rect(Rect2i(1, 1, 3, 3), blip[1])
		_outline(dot, [blip[1]])
		_save(blip[0], dot)
	quit()


# --- Shapes. Points are measured from the middle of the picture ---

func _canvas(width: int) -> Image:
	return Image.create(width, width, false, Image.FORMAT_RGBA8)


## How far out a point is, counted in flat-sided rings.
func _octagon(at: Vector2) -> float:
	return maxf(maxf(absf(at.x), absf(at.y)), (absf(at.x) + absf(at.y)) / sqrt(2.0))


func _paint(image: Image, color: Color, inside: Callable) -> void:
	for y in image.get_height():
		for x in image.get_width():
			if inside.call(Vector2(x + 0.5, y + 0.5) - Vector2(image.get_size()) / 2.0):
				image.set_pixel(x, y, color)


## Light falls from the top left: 1 on an edge facing it, 0 on one facing away.
func _light(at: Vector2) -> float:
	var side := Vector2.from_angle(snappedf(at.angle(), PI / 4.0))
	return side.dot(Vector2(-1, -1).normalized()) * 0.5 + 0.5


func _grit(x: int, y: int) -> float:
	return float(hash(Vector2i(x, y)) % 1000) / 1000.0


func _steel(shade: float, alpha: float) -> Color:
	return Color(STEEL[clampi(int(shade * STEEL.size()), 0, STEEL.size() - 1)], alpha)


## The ring a stick moves in: a steel rim with notches, and a faint dark floor.
func _plate(image: Image, floor_alpha: float) -> void:
	var middle := Vector2(image.get_size()) / 2.0
	for y in image.get_height():
		for x in image.get_width():
			var at := Vector2(x + 0.5, y + 0.5) - middle
			var inward := middle.x - _octagon(at)
			var grit := _grit(x, y)
			if inward < 0.0:
				continue
			if inward < 1.0 or (inward >= 5.0 and inward < 6.0):
				image.set_pixel(x, y, Color(OUTLINE, 0.7))
			elif inward < 5.0:
				var notch := minf(absf(at.x), absf(at.y)) < 2.0
				var shade := 0.1 if notch else 0.3 + _light(at) * 0.45 + (grit - 0.5) * 0.3
				image.set_pixel(x, y, _steel(shade, 0.75))
			else:
				image.set_pixel(x, y, Color(STEEL[0] if grit < 0.85 else STEEL[2], floor_alpha))


## Red plating just inside the rim, from where Player.FIRE_PUSH is reached. It is
## cut into segments, so it reads as a band and not as a second rim.
func _fire_band(image: Image, lit: bool) -> void:
	var middle := Vector2(image.get_size()) / 2.0
	var start := TouchControls.AIM_REACH / TouchControls.PIXEL * Player.FIRE_PUSH
	for y in image.get_height():
		for x in image.get_width():
			var at := Vector2(x + 0.5, y + 0.5) - middle
			var out := _octagon(at)
			if out < start - 1.0 or middle.x - out < 6.0:
				continue
			var across := minf(absf(absf(at.x) - absf(at.y)) / sqrt(2.0), minf(absf(at.x), absf(at.y)))
			if out < start or across < 1.0:
				image.set_pixel(x, y, Color(OUTLINE, 0.6))
			else:
				var worn := _grit(x + 200, y) < 0.2
				var red := RED if lit else RED.darkened(0.25)
				image.set_pixel(x, y, Color(red.darkened(0.25) if worn else red, 0.85 if lit else 0.65))


## A raised button: lit slanted edges around a flat, worn top.
func _knob(image: Image) -> void:
	var middle := Vector2(image.get_size()) / 2.0
	for y in image.get_height():
		for x in image.get_width():
			var at := Vector2(x + 0.5, y + 0.5) - middle
			var inward := middle.x - _octagon(at)
			var grit := _grit(x + 100, y)
			if inward < 0.0:
				continue
			if inward < 1.0:
				image.set_pixel(x, y, Color(OUTLINE, 0.85))
			elif inward < 4.0:
				image.set_pixel(x, y, _steel(0.2 + _light(at) * 0.75 + (grit - 0.5) * 0.15, 0.85))
			else:
				var shade := 0.25 if grit < 0.75 else (0.4 if grit < 0.94 else 0.55)
				image.set_pixel(x, y, _steel(shade, 0.6))


## How far a pixel is from the nearest edge of a picture with slanted corners.
func _inward(at: Vector2i, extent: Vector2i, cut: int) -> int:
	var far := extent - Vector2i.ONE - at
	var side := mini(mini(at.x, far.x), mini(at.y, far.y))
	return mini(side, mini(at.x, far.x) + mini(at.y, far.y) - cut)


## A steel rim around a dark floor. The chosen one has a pale rim.
func _slot(extent: Vector2i, chosen: bool) -> Image:
	var image := Image.create(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	for y in extent.y:
		for x in extent.x:
			var inward := _inward(Vector2i(x, y), extent, 2)
			var grit := _grit(x + 300, y)
			if inward < 0:
				continue
			if inward == 0 or inward == 3:
				image.set_pixel(x, y, Color(OUTLINE, 0.85))
			elif inward < 3:
				# Lit from above and the left, like the rest.
				var lit := y < 3 or (x < 3 and y < extent.y - 3)
				var shade := (0.62 if lit else 0.35) + (grit - 0.5) * 0.25
				image.set_pixel(x, y, ICON.darkened(0.0 if lit else 0.2) if chosen else _steel(shade, 0.9))
			else:
				image.set_pixel(x, y, Color(STEEL[1 if chosen else 0] if grit < 0.88 else STEEL[2], 0.7 if chosen else 0.55))
	return image


## The inventory's plate. It is stretched to size by repeating its middle, so each
## of its pixels is saved as large as the game draws them.
func _panel() -> Image:
	var extent := Vector2i.ONE * 48
	var image := Image.create(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	for y in extent.y:
		for x in extent.x:
			var inward := _inward(Vector2i(x, y), extent, 4)
			var grit := _grit(x + 400, y)
			if inward < 0:
				continue
			if inward == 0 or inward == 4:
				image.set_pixel(x, y, OUTLINE)
			elif inward < 4:
				var lit := y < 4 or (x < 4 and y < extent.y - 4)
				image.set_pixel(x, y, _steel((0.62 if lit else 0.35) + (grit - 0.5) * 0.25, 1.0))
			else:
				image.set_pixel(x, y, Color(STEEL[0] if grit < 0.93 else STEEL[1], 0.94))
	var large := int(TouchControls.PIXEL)
	image.resize(extent.x * large, extent.y * large, Image.INTERPOLATE_NEAREST)
	return image


func _backpack() -> Image:
	var colors := {"o": OUTLINE, "l": Color("a8835a"), "m": Color("86643f"), "d": Color("62472c"), "s": Color("463421"), "b": Color("c9ccc6")}
	var half := BACKPACK[0].length()
	var image := Image.create(half * 2, BACKPACK.size(), false, Image.FORMAT_RGBA8)
	for y in BACKPACK.size():
		for x in half * 2:
			var mark := BACKPACK[y][mini(x, half * 2 - 1 - x)]
			if mark == ".":
				continue
			var color: Color = colors[mark]
			if mark in ["l", "m", "d"]:
				# Darker towards the right, away from the light, and a little worn.
				color = color.darkened(0.22 if x > half * 1.5 else 0.0).lightened(0.08 if _grit(x + 500, y) > 0.88 else 0.0)
			image.set_pixel(x, y, color)
	return image


## A steel rim around a hole for the map, with a plate for each compass letter.
func _minimap_frame() -> Image:
	var image := _canvas(Minimap.FRAME)
	var last := Minimap.FRAME - 1
	for y in Minimap.FRAME:
		for x in Minimap.FRAME:
			var inward := mini(mini(x, y), mini(last - x, last - y))
			# Corners are cut at a slant, like those of the sticks.
			var slant := mini(mini(x + y, last - x + y), mini(x + last - y, last - x + last - y)) - 4
			inward = mini(inward, slant)
			if inward < 0 or inward >= Minimap.RIM:
				continue
			if inward == 0 or inward == Minimap.RIM - 1:
				image.set_pixel(x, y, OUTLINE)
			else:
				var at := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * Minimap.FRAME / 2.0
				image.set_pixel(x, y, _steel(0.3 + _light(at) * 0.45 + (_grit(x, y) - 0.5) * 0.3, 1.0))
	var middle := Minimap.FRAME / 2
	for letter: String in LETTERS:
		var at: Vector2i = { "N": Vector2i(middle, 5), "E": Vector2i(last - 5, middle), "S": Vector2i(middle, last - 5), "W": Vector2i(5, middle) }[letter]
		var plate := Rect2i(at - Vector2i(5, 5), Vector2i(11, 11))
		image.fill_rect(plate, OUTLINE)
		image.fill_rect(plate.grow(-1), STEEL[2])
		image.fill_rect(plate.grow(-2), STEEL[0])
		var rows: Array = LETTERS[letter]
		for y in 5:
			for x in 5:
				if rows[y][x] == "#":
					image.set_pixelv(at + Vector2i(x - 2, y - 2), YELLOW if letter == "N" else ICON)
	return image


## The player's arrow in every direction side by side, clockwise from north.
func _minimap_arrows() -> Image:
	const WIDTH := Minimap.ARROW
	var strip := Image.create(WIDTH * Minimap.ARROW_TURNS, WIDTH, false, Image.FORMAT_RGBA8)
	for i in Minimap.ARROW_TURNS:
		var ahead := Vector2.UP.rotated(TAU * i / Minimap.ARROW_TURNS)
		var side := ahead.orthogonal()
		var arrow := _canvas(WIDTH)
		_paint(arrow, BLUE, func(at: Vector2) -> bool:
			var along := at.dot(ahead)
			var out := absf(at.dot(side))
			# Long and narrow, or on a slant all three points look like the tip.
			return out < (5.6 - along) * 0.36 and along > -3.6 - out * 0.3)
		_paint(arrow, BLUE_SHADE, func(at: Vector2) -> bool:
			var pixel := Vector2i((at + Vector2.ONE * WIDTH / 2.0).floor())
			return arrow.get_pixelv(pixel).a > 0.0 and at.dot(side) * signf(side.dot(Vector2(1, 1)) + 0.01) > 0.4)
		_outline(arrow, [BLUE, BLUE_SHADE])
		strip.blit_rect(arrow, Rect2i(0, 0, WIDTH, WIDTH), Vector2i(i * WIDTH, 0))
	return strip


func _stamp(image: Image, rows: Array[String], color: Color) -> void:
	var corner := (image.get_size() - Vector2i(rows[0].length(), rows.size())) / 2
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == "#":
				image.set_pixelv(corner + Vector2i(x, y), color)


## A dark line around everything painted in the given colours.
func _outline(image: Image, colors: Array[Color]) -> void:
	var before: Image = image.duplicate()
	var bounds := Rect2i(Vector2i.ZERO, image.get_size())
	var is_icon := func(at: Vector2i) -> bool:
		return bounds.has_point(at) and colors.any(func(c: Color) -> bool: return before.get_pixelv(at).to_rgba32() == c.to_rgba32())
	for y in image.get_height():
		for x in image.get_width():
			var at := Vector2i(x, y)
			if is_icon.call(at):
				continue
			for step: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if is_icon.call(at + step):
					image.set_pixelv(at, OUTLINE)


func _save(texture_name: String, image: Image) -> void:
	var path := "res://ui/%s.png" % texture_name
	image.save_png(path)
	print("made ", path)
