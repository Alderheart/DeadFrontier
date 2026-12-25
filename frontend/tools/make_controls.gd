extends SceneTree
## Makes the pixel art for the touch controls, gear button, hotbar, inventory, minimap and the player's bars in res://ui,
## and the icons of gear in res://gear. Run:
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

## For the jump and crouch buttons.
const JUMPER: Array[String] = [
	"........###.......",
	"........####......",
	".##.....####...##.",
	"..##.....##...##..",
	"...###.#####.##...",
	"....##########....",
	"......######......",
	"......#####.......",
	"......#####.......",
	".....#######......",
	"...####..####.....",
	"..###......###....",
	"..##......###.....",
	"...##....###......",
	"....##............",
	"..................",
	"......#####.......",
	"...###########....",
]
const CROUCHER: Array[String] = [
	".........###......",
	".........####.....",
	".........####.....",
	"......##..##......",
	"....######........",
	"...##########.....",
	"..######..######..",
	"..#####......###..",
	"..#####...........",
	"..############....",
	"..#############...",
	"...#####....###...",
	"....####....##....",
	"..#####.....##....",
	".####.......##....",
	".###........####..",
]

## A car's brake.
const PEDAL: Array[String] = [
	"......####......",
	"......####......",
	"......####......",
	"......####......",
	"################",
	"################",
	"##............##",
	"################",
	"################",
	"##............##",
	"################",
	"################",
	"##............##",
	"################",
	".##############.",
]

## For the reload button. The tip is stamped in the same place.
const CARTRIDGE: Array[String] = [
	".....",
	".....",
	".....",
	".....",
	"#####",
	"#####",
	"#####",
	"#####",
	"#####",
	".....",
	"#####",
]
const CARTRIDGE_TIP: Array[String] = [
	"..#..",
	".###.",
	".###.",
	"#####",
	".....",
	".....",
	".....",
	".....",
	".....",
	".....",
	".....",
]
const BRASS := Color("d9a441")
const COPPER := Color("b8673a")

## What can be done with a car: see ActionButtons.
const USES := {
	"lock": [
		"....######....",
		"...########...",
		"..###....###..",
		"..##......##..",
		"..##......##..",
		"..##......##..",
		"##############",
		"##############",
		"######..######",
		"#####....#####",
		"######..######",
		"######..######",
		"######..######",
		"##############",
		"##############",
	],
	"door": [
		".......########.",
		".....###......#.",
		"....##........#.",
		"...##.........#.",
		"..##..........#.",
		".##...........#.",
		"##............#.",
		"################",
		"################",
		"###########..###",
		"################",
		"################",
		"################",
		"################",
		".##############.",
	],
	"search": [
		"....######......",
		"..##########....",
		".###......###...",
		".##........##...",
		"##..........##..",
		"##..........##..",
		"##..........##..",
		"##..........##..",
		".##........##...",
		".###......###...",
		"..##########....",
		"....#########...",
		"...........####.",
		"............####",
		".............##.",
	],
	"key": [
		"...#####........",
		"..#######.......",
		".###...###......",
		".##.....##......",
		".##.....##......",
		".###...###......",
		"..#######.......",
		"...######.......",
		".......###......",
		"........###.....",
		".........###....",
		"..........###.#.",
		"...........####.",
		"............####",
		"...........#.###",
		"..............#.",
	],
	"leave": [
		"##########......",
		"##########......",
		"##..............",
		"##........##....",
		"##........###...",
		"##........####..",
		"##...##########.",
		"##...###########",
		"##...##########.",
		"##........####..",
		"##........###...",
		"##........##....",
		"##..............",
		"##########......",
		"##########......",
	],
}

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
## The body, by the parts that have health of their own. Each is the left half of its
## outline, seen from the front. They meet without gaps.
const BODY := {
	"head": [Vector2(26, 1), Vector2(22, 2), Vector2(19, 5), Vector2(18, 10), Vector2(19, 15), Vector2(22, 19), Vector2(22, 24), Vector2(26, 24)],
	"torso": [
		Vector2(26, 24), Vector2(22, 24), Vector2(20, 26), Vector2(14, 28), Vector2(14, 41), Vector2(16, 52), Vector2(15, 60), Vector2(14, 68), Vector2(26, 73),
	],
	"arms": [
		Vector2(14, 28), Vector2(10, 30), Vector2(8, 35), Vector2(7, 44), Vector2(5, 53), Vector2(3, 63), Vector2(2, 69), Vector2(4, 74), Vector2(7, 73), Vector2(8, 66),
		Vector2(11, 55), Vector2(13, 47), Vector2(14, 41),
	],
	"legs": [
		Vector2(14, 68), Vector2(13, 78), Vector2(15, 92), Vector2(14, 100), Vector2(16, 113), Vector2(12, 118), Vector2(12, 120), Vector2(21, 120), Vector2(22, 113),
		Vector2(23, 100), Vector2(23, 92), Vector2(25, 74), Vector2(26, 73),
	],
}
const BODY_SIZE := Vector2i(52, 122)
## Faint lines on it, also for the left half: ribs, middle, belly and knees.
const BODY_LINES := [
	[Vector2(25, 41), Vector2(20, 43), Vector2(16, 40)], [Vector2(25, 30), Vector2(25, 62)],
	[Vector2(25, 50), Vector2(21, 50)], [Vector2(25, 57), Vector2(21, 57)], [Vector2(17, 92), Vector2(21, 92)],
]
## Gear -> shapes, each a color and halves of its outline. Later ones lie on top.
const CLOTHES := {
	"vest": [
		[Color("5a6044"), [Vector2(20, 13), Vector2(15, 9), Vector2(14, 3), Vector2(8, 3), Vector2(8, 13), Vector2(5, 17), Vector2(5, 37), Vector2(20, 37)]],
		[Color("6d7352"), [Vector2(18, 22), Vector2(8, 22), Vector2(8, 33), Vector2(18, 33)]],
		[Color("474c36"), [Vector2(18, 21), Vector2(8, 21), Vector2(8, 25), Vector2(18, 25)]],
	],
	# The game gives these three their color, so they are pale here.
	"tshirt": [
		[Color("d8d8d8"), [Vector2(20, 8), Vector2(16, 7), Vector2(14, 4), Vector2(7, 7), Vector2(1, 16), Vector2(6, 20), Vector2(9, 16), Vector2(9, 37), Vector2(20, 37)]],
	],
	"jeans": [
		[Color("d8d8d8"), [Vector2(20, 3), Vector2(10, 3), Vector2(8, 20), Vector2(8, 37), Vector2(16, 37), Vector2(19, 15), Vector2(20, 14)]],
		[Color("b4b4b4"), [Vector2(20, 3), Vector2(10, 3), Vector2(10, 6), Vector2(20, 6)]],
		[Color("bcbcbc"), [Vector2(17, 7), Vector2(11, 7), Vector2(10, 12), Vector2(14, 12)]],
		[Color("eeeeee"), [Vector2(16, 34), Vector2(8, 34), Vector2(8, 37), Vector2(16, 37)]],
	],
	"cargo_pants": [
		[Color("d8d8d8"), [Vector2(20, 3), Vector2(9, 3), Vector2(6, 20), Vector2(5, 37), Vector2(16, 37), Vector2(19, 15), Vector2(20, 14)]],
		[Color("b4b4b4"), [Vector2(20, 3), Vector2(9, 3), Vector2(9, 6), Vector2(20, 6)]],
		[Color("c4c4c4"), [Vector2(12, 17), Vector2(4, 17), Vector2(3, 27), Vector2(11, 27)]],
		[Color("a4a4a4"), [Vector2(12, 17), Vector2(4, 17), Vector2(4, 20), Vector2(12, 20)]],
	],
}
## Shows faintly in the empty slot for a jacket. There is no jacket to wear yet.
const JACKET := [
	[Color("4d5f73"), [Vector2(20, 4), Vector2(13, 4), Vector2(6, 8), Vector2(2, 20), Vector2(1, 34), Vector2(7, 35), Vector2(9, 22), Vector2(9, 37), Vector2(20, 37)]],
	[Color("37475a"), [Vector2(20, 9), Vector2(16, 3), Vector2(12, 4), Vector2(18, 14), Vector2(18, 37), Vector2(20, 37)]],
	[Color("37475a"), [Vector2(16, 26), Vector2(11, 26), Vector2(11, 33), Vector2(16, 33)]],
]
const NORTH: Array[String] = ["#...#", "##..#", "#.#.#", "#..##", "#...#"]
const WATER := Color("4fa8e8") # as the thirst bar
## As the hunger bar.
const BROWN := Color("c47a45")
## Other players' arrows on the minimap, and the side of them away from the light. Green
## would not show on grass.
const FRIEND := Color("ffff45")
const FRIEND_SHADE := Color("8dae3b")
## The player's own arrow, on the full map.
const OWN := Color("5cc8ff")
const OWN_SHADE := Color("2f86c9")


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

	for drawing: Array in [["jump", JUMPER, ICON], ["crouch", CROUCHER, ICON], ["crouch_on", CROUCHER, YELLOW]]:
		var stance := _canvas(40)
		_knob(stance)
		_stamp(stance, drawing[1], drawing[2])
		_outline(stance, [drawing[2]])
		_save(drawing[0], stance)

	var brake := _canvas(40)
	_knob(brake)
	_stamp(brake, PEDAL, RED)
	_outline(brake, [RED])
	_save("brake", brake)

	# A cartridge inside an arrow that goes round, as in most games.
	var reload := _canvas(40)
	_knob(reload)
	_paint(reload, ICON, func(at: Vector2) -> bool:
		var turned := wrapf(at.angle() + PI / 2.0, 0.0, TAU)
		var ring := absf(at.length() - 11.5) < 1.3 and turned > 0.75
		# The head sits at the open end of the ring and points to the right.
		var head := at - Vector2(0.0, -11.5)
		return ring or (head.x > -1.0 and absf(head.y) < (5.0 - head.x) * 0.8))
	_stamp(reload, CARTRIDGE, BRASS)
	_stamp(reload, CARTRIDGE_TIP, COPPER)
	_outline(reload, [ICON, BRASS, COPPER])
	_save("reload", reload)

	# The sights of a gun as the eye lines them up: a post in a notch. Lit while in use.
	for lit: bool in [false, true]:
		var sights := _canvas(40)
		_knob(sights)
		var metal := YELLOW if lit else ICON
		_paint(sights, metal, func(at: Vector2) -> bool:
			var notch := absf(at.x) < 13.0 and at.y > -4.0 and at.y < 10.0 and not (absf(at.x) < 7.0 and at.y < 5.0)
			return notch or (absf(at.x) < 3.0 and at.y > -4.0 and at.y < 5.0))
		_paint(sights, RED, func(at: Vector2) -> bool: return Vector2(at.x, at.y + 9.0).length() < 3.2)
		_outline(sights, [metal, RED])
		_save("aim_on" if lit else "aim", sights)

	for use: String in USES:
		var plate := _canvas(40)
		_knob(plate)
		var rows: Array[String] = []
		rows.assign(USES[use])
		_stamp(plate, rows, ICON)
		_outline(plate, [ICON])
		_save("use_" + use, plate)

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
	for part: String in BODY:
		_save("body_" + part, _outlined_part(part))
	_backpack().save_png("res://gear/backpack.png")
	_save("slot_jacket", _sewn(Vector2i(40, 40), JACKET))
	for garment: String in CLOTHES:
		_sewn(Vector2i(40, 40), CLOTHES[garment]).save_png("res://gear/%s.png" % garment)
	var cross := _canvas(15)
	_paint(cross, ICON, func(at: Vector2) -> bool:
		return absf(absf(at.x) - absf(at.y)) < 1.1 and maxf(absf(at.x), absf(at.y)) < 5.0)
	_outline(cross, [ICON])
	_save("close", cross)

	_save("minimap_frame", _minimap_frame())
	_save("minimap_north", _minimap_north())
	_save("minimap_cross", _minimap_cross())
	_save("minimap_friend", _minimap_arrow(FRIEND, FRIEND_SHADE))
	_save("map_player", _minimap_arrow(OWN, OWN_SHADE))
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


## One part of the body as an outline that is nearly empty inside. White, for the game
## to color by how hurt the part is. Where parts meet, the line is faint.
func _outlined_part(part: String) -> Image:
	var image := Image.create(BODY_SIZE.x, BODY_SIZE.y, false, Image.FORMAT_RGBA8)
	for y in BODY_SIZE.y:
		for x in BODY_SIZE.x:
			if _part_at(x, y) != part:
				continue
			var around := [_part_at(x - 1, y), _part_at(x + 1, y), _part_at(x, y - 1), _part_at(x, y + 1)]
			var alpha := 0.16 if y % 2 == 0 else 0.22
			if around.has(""):
				alpha = 1.0
			elif around.any(func(other: String) -> bool: return other != part) or _is_on_body_line(x, y):
				alpha = 0.45
			image.set_pixel(x, y, Color(1, 1, 1, alpha))
	return image


## The part of the body at a pixel, or "" beside it.
func _part_at(x: int, y: int) -> String:
	var at := Vector2(mini(x, BODY_SIZE.x - 1 - x) + 0.5, y + 0.5)
	for part: String in BODY:
		if Geometry2D.is_point_in_polygon(at, PackedVector2Array(BODY[part])):
			return part
	return ""


func _is_on_body_line(x: int, y: int) -> bool:
	var at := Vector2(mini(x, BODY_SIZE.x - 1 - x), y)
	for line: Array in BODY_LINES:
		for i in line.size() - 1:
			if Geometry2D.get_closest_point_to_segment(at, line[i], line[i + 1]).distance_to(at) <= 0.5:
				return true
	return false


## Clothes, from flat shapes given by the left half of their outline, from
## the top down. The right half mirrors it. Each shape gets a light and a dark edge.
func _sewn(extent: Vector2i, shapes: Array) -> Image:
	var image := Image.create(extent.x, extent.y, false, Image.FORMAT_RGBA8)
	var used: Array[Color] = []
	for shape: Array in shapes:
		var color: Color = shape[0]
		var outlines: Array[PackedVector2Array] = []
		for half: Array in shape.slice(1):
			var left := PackedVector2Array(half)
			outlines.append(left)
			var right := PackedVector2Array()
			for point in left:
				right.append(Vector2(extent.x - point.x, point.y))
			outlines.append(right)
		var inside := func(x: int, y: int) -> bool:
			return outlines.any(func(o: PackedVector2Array) -> bool: return Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), o))
		var tones: Array[Color] = [color.lightened(0.18), color, color.darkened(0.1), color.darkened(0.28)]
		used.append_array(tones)
		for y in extent.y:
			for x in extent.x:
				if not inside.call(x, y):
					continue
				var tone := 1 if _grit(x + 600, y) < 0.85 else 2
				if not inside.call(x + 1, y) or not inside.call(x, y + 1) or not inside.call(x + 2, y):
					tone = 3
				elif not inside.call(x - 1, y) or not inside.call(x, y - 1):
					tone = 0
				image.set_pixel(x, y, tones[tone])
	_outline(image, used)
	return image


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


## A round steel rim around a hole for the map.
func _minimap_frame() -> Image:
	var image := _canvas(Minimap.FRAME)
	for y in Minimap.FRAME:
		for x in Minimap.FRAME:
			var at := Vector2(x + 0.5, y + 0.5) - Vector2.ONE * Minimap.FRAME / 2.0
			var inward := Minimap.FRAME / 2.0 - at.length()
			if inward < 0.0 or inward >= Minimap.RIM:
				continue
			if inward < 1.0 or inward >= Minimap.RIM - 1:
				image.set_pixel(x, y, OUTLINE)
			else:
				image.set_pixel(x, y, _steel(0.3 + _light(at) * 0.45 + (_grit(x, y) - 0.5) * 0.3, 1.0))
	return image


## The N on its plate. A round one, as it moves along a round frame.
func _minimap_north() -> Image:
	var plate := _canvas(Minimap.PLATE)
	for ring: Array in [[5.6, OUTLINE], [4.6, STEEL[2]], [3.7, STEEL[0]]]:
		_paint(plate, ring[1], func(at: Vector2) -> bool: return at.length() < ring[0])
	_stamp(plate, NORTH, YELLOW)
	return plate


## Marks the middle of the map.
func _minimap_cross() -> Image:
	var cross := _canvas(Minimap.CROSS)
	_paint(cross, ICON, func(at: Vector2) -> bool:
		return minf(absf(at.x), absf(at.y)) < 0.5 and maxf(absf(at.x), absf(at.y)) < 2.5)
	_outline(cross, [ICON])
	return cross


## A player's arrow, pointing up.
func _minimap_arrow(color: Color, shaded: Color) -> Image:
	var arrow := _canvas(Minimap.ARROW)
	_paint(arrow, color, func(at: Vector2) -> bool:
		return absf(at.x) < (5.6 + at.y) * 0.36 and at.y < 3.6 + absf(at.x) * 0.3)
	_paint(arrow, shaded, func(at: Vector2) -> bool:
		var pixel := Vector2i((at + Vector2.ONE * Minimap.ARROW / 2.0).floor())
		return arrow.get_pixelv(pixel).a > 0.0 and at.x > 0.4)
	_outline(arrow, [color, shaded])
	return arrow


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
