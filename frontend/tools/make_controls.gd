extends SceneTree
## Makes the pixel art for the touch controls in res://ui. Run:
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
## "o" is the dark gap between two fingers, "r" the marks of the tap.
const HAND: Array[String] = [
	".....r..........",
	"r....r....r.....",
	".r.......r......",
	"................",
	"....###.........",
	"....###.........",
	"....###.........",
	"....###.........",
	"....###.........",
	"....###oo.......",
	"....###o##oo....",
	"....###o##o##oo.",
	"#...###o##o##o##",
	"##..###o##o##o##",
	"###o############",
	".##o############",
	".###############",
	"..##############",
	"..#############.",
	"...############.",
	"....##########..",
	"....##########..",
]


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
		var ring := _canvas(85)
		_plate(ring, 0.3)
		_fire_band(ring, firing)
		_save("stick_aim_base" + suffix, ring)

		var aim := _canvas(39)
		_knob(aim)
		var sight := RED if firing else ICON
		_paint(aim, sight, func(at: Vector2) -> bool:
			var circle := absf(at.length() - 7.5) < 1.0
			var tick := minf(absf(at.x), absf(at.y)) < 1.0 and at.length() > 4.5 and at.length() < 13.0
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

	var tap := _canvas(36)
	_paint(tap, ICON, func(at: Vector2) -> bool:
		var out := _octagon(at)
		return out > 14.0 and out < 16.0 and minf(absf(at.x), absf(at.y)) > 4.0)
	_outline(tap, [ICON])
	_save("tap_mark", tap)

	var hint := _canvas(26)
	_stamp(hint, HAND, ICON)
	_outline(hint, [ICON, RED])
	_save("tap_hint", hint)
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


func _stamp(image: Image, rows: Array[String], color: Color) -> void:
	var corner := (image.get_size() - Vector2i(rows[0].length(), rows.size())) / 2
	for y in rows.size():
		for x in rows[y].length():
			match rows[y][x]:
				"#": image.set_pixelv(corner + Vector2i(x, y), color)
				"o": image.set_pixelv(corner + Vector2i(x, y), OUTLINE)
				"r": image.set_pixelv(corner + Vector2i(x, y), RED)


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
