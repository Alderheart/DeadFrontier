class_name FarLook
extends RefCounted
## The colors of the far view (see FarView). Far off, a wall is one color and not a
## picture of bricks, and that color has to be the one its bricks add up to, or a house
## would change color as its chunk is built. So each is worked out from the picture
## that the same thing is drawn with nearby, by the rules of the shader that draws it
## there. Change a picture and the far view follows. Change one of those shaders and the
## rule here has to follow by hand: tools/check_far_colors.gd draws both and says how
## far apart they are.
##
## Two things make these rules simple. From far off a shader reads the small copies of
## its picture, and the smallest holds the picture's average, so a rule here is the
## shader's own, worked out for that one average pixel. And a color here is what a shader
## writes to ALBEDO. The engine takes that for a color as a picture stores it and makes
## light of it afterwards, so averages are of stored colors too.

## What a vertex is, in the alpha of its color (see far.gdshader).
enum Kind { GROUND, STRIP, WALL, ROOF, WATER, PLAIN }

## The tints that Town gives roads, sidewalks and driveways.
const ROAD_TINT := Color(1.0, 0.95, 0.86)
const SIDEWALK_TINT := Color(1.3, 1.26, 1.16)
const DRIVEWAY_TINT := Color(2.3, 2.2, 2.0)
## sunlit.gdshaderinc's IN_SUN.
const IN_SUN := Color(0.3, 0.31, 0.34)
## The shade of a sidewalk's slabs on average (sidewalk.gdshader). Their joints are
## thinner than a pixel from afar and no longer show.
const SLAB_SHADE := 0.99
## What building_walls.gdshader has for brick: the color of mortar, the lightness at which
## it begins and the span over which it takes over, and how much lighter bricks are.
const MORTAR := Color(0.62, 0.59, 0.54)
const MORTAR_FROM := 0.58
const MORTAR_SPAN := 0.32
const BRICK_LIGHT := 1.1
## Both shaders make a pixel this much lighter than its picture says.
const PICTURE_LIGHT := 1.6
## How much of the room behind it a pane hides from afar (window_glass.gdshader), and
## what shows of that room.
const GLASS_COVER := 0.93
const DARK_ROOM := Color(0.02, 0.02, 0.02)

## How light each WallFinishes.Kind is on average, and how much of a brick wall is the
## color of mortar.
var wall_light := PackedFloat32Array()
var mortar := 0.0
## The same for each RoofMaker.Cover that has a picture.
var roof_light := PackedFloat32Array()
## As the vertices of the far view carry them (see stored()).
var road: Color
var footpath: Color
var sidewalk: Color
var driveway: Color
var water: Color
## As shaders reckon with them: the frame and the panes of a window, and bare ground.
var frame: Color
var pane: Color
var ground: Color
## True once every picture is read (see work()).
var ready := false

## How light the grass is that land is tinted from, over what Town tells ground.gdshader
## it is.
var _land_light := 1.0
var _jobs: Array[Callable] = []


func _init() -> void:
	# Every pixel is read. Boards and bricks repeat, and reading only every fourth
	# pixel would count their joints far too often or not at all. That takes a while,
	# so it is done a picture at a time (see work()).
	var walls := Town.WALLS.get_image()
	wall_light.resize(WallFinishes.Kind.size())
	for kind in WallFinishes.Kind.size():
		_jobs.append(_read_wall.bind(walls, kind))
	var tiles := Town.ROOF_TILES.get_image()
	roof_light.resize(tiles.get_width() / tiles.get_height())
	for cover in roof_light.size():
		_jobs.append(_read_roof.bind(tiles, cover))
	_jobs.append(_read_roads)
	_jobs.append(_read_sidewalks)
	_jobs.append(_read_grass)
	_jobs.append(_read_window)
	water = stored(WorldMap.AREA_COLORS.water, Kind.WATER)


## Reads more pictures until a time in microseconds. True once all are read.
func work(until: int) -> bool:
	while not _jobs.is_empty():
		_jobs.pop_front().call()
		if Time.get_ticks_usec() >= until:
			break
	ready = _jobs.is_empty()
	return ready


## A color as a vertex of the far view carries it. It is stored as a square root, because
## a vertex has only 256 steps of each and dark roofs would show them.
static func stored(albedo: Color, kind: Kind) -> Color:
	return Color(sqrt(clampf(albedo.r, 0.0, 1.0)), sqrt(clampf(albedo.g, 0.0, 1.0)), sqrt(clampf(albedo.b, 0.0, 1.0)), kind / float(Kind.size() - 1))


## A wall of some kind and color, as building_walls.gdshader shows it from afar.
func wall(kind: int, color: Color) -> Color:
	# The shader's own softer curve.
	var base := Color(pow(color.r, 1.4), pow(color.g, 1.4), pow(color.b, 1.4))
	if kind == WallFinishes.Kind.BRICK:
		base = base.lerp(MORTAR, mortar)
	return stored(base * wall_light[kind], Kind.WALL)


## A roof with some cover and color, as roof.gdshader does.
func roof(cover: int, color: Color) -> Color:
	var base := Color(pow(color.r, 2.2), pow(color.g, 2.2), pow(color.b, 2.2))
	return stored(base * (roof_light[cover] if cover < roof_light.size() else 1.0), Kind.ROOF)


## Land of one of WorldMap.AREA_COLORS, as ground.gdshader tints its grass.
func land(color: Color) -> Color:
	return stored(Color(pow(color.r, 2.2), pow(color.g, 2.2), pow(color.b, 2.2)) * _land_light, Kind.GROUND)


func _read_wall(walls: Image, kind: int) -> void:
	var across := walls.get_height()
	var light := _average(walls, Rect2i(kind * across, 0, across, across)).r
	wall_light[kind] = light * PICTURE_LIGHT
	if kind == WallFinishes.Kind.BRICK:
		mortar = clampf((light - MORTAR_FROM) / MORTAR_SPAN, 0.0, 1.0)
		wall_light[kind] = lerpf(light * PICTURE_LIGHT * BRICK_LIGHT, 1.0, mortar)


func _read_roof(tiles: Image, cover: int) -> void:
	var across := tiles.get_height()
	roof_light[cover] = _average(tiles, Rect2i(cover * across, 0, across, across)).r * PICTURE_LIGHT


func _read_roads() -> void:
	road = stored(_average(Town.ASPHALT.get_image()) * ROAD_TINT * IN_SUN, Kind.STRIP)
	footpath = stored(_average(Town.CONCRETE.get_image()) * IN_SUN, Kind.STRIP)


func _read_sidewalks() -> void:
	var slab := _average(Town.SIDEWALK.get_image()) * SLAB_SHADE * IN_SUN
	sidewalk = stored(slab * SIDEWALK_TINT, Kind.STRIP)
	driveway = stored(slab * DRIVEWAY_TINT, Kind.STRIP)


## Grass holds several tiles, and ground.gdshader lays the first ones far more often.
func _read_grass() -> void:
	var grass := Town.GRASS.get_image()
	var tile := grass.get_size() / Town.GRASS_TILES
	var count := Town.GRASS_TILES.x * Town.GRASS_TILES.y
	ground = Color(0, 0, 0)
	for i in count:
		# The shader picks tile `luck cubed times count`, rounded down.
		var share := pow((i + 1.0) / count, 1.0 / 3.0) - pow(float(i) / count, 1.0 / 3.0)
		# One pixel in nine, as grass has no pattern to fall in step with.
		var color := _average(grass, Rect2i(i % Town.GRASS_TILES.x * tile.x, i / Town.GRASS_TILES.x * tile.y, tile.x, tile.y), 3)
		ground += color * share
	ground.a = 1.0
	_land_light = (ground.r * 0.3 + ground.g * 0.59 + ground.b * 0.11) / Town._average_light(Town.GRASS)


## A sash window with nothing behind it: its frame, and all that is inside the frame
## as one color.
func _read_window() -> void:
	var picture := Town.WINDOWS.get_image()
	var sash: Dictionary = Windows.KINDS.sash
	var whole := Rect2i(0, sash.row, roundi(sash.width * Windows.PIXELS), roundi((sash.top - sash.bottom) * Windows.PIXELS))
	var inside := whole.grow(-roundi(Windows.FRAME_WIDTH * Windows.PIXELS))
	var around := Color(0, 0, 0)
	var within := Vector3.ZERO
	var solid := 0
	for y in range(whole.position.y, whole.end.y):
		for x in range(whole.position.x, whole.end.x):
			var pixel := picture.get_pixel(x, y)
			if inside.has_point(Vector2i(x, y)):
				if pixel.a < 0.95:
					pixel = pixel.lerp(DARK_ROOM, 1.0 - GLASS_COVER) if pixel.a > 0.05 else DARK_ROOM
				# These pixels are not blended nearby, each is seen or not. So what a
				# pane and the bar across it add up to is their light, not their colors.
				within += Vector3(light_of(pixel.r), light_of(pixel.g), light_of(pixel.b))
			elif pixel.a >= 0.95:
				around += Color(pixel.r, pixel.g, pixel.b, 0.0)
				solid += 1
	frame = around / maxf(solid, 1.0)
	frame.a = 1.0
	within /= maxf(inside.get_area(), 1.0)
	pane = Color(albedo_of(within.x), albedo_of(within.y), albedo_of(within.z))


## The average color of a picture or a part of it, as stored. `step` reads one pixel in
## so many, each way.
static func _average(image: Image, part := Rect2i(), step := 1) -> Color:
	if part.size == Vector2i.ZERO:
		part = Rect2i(Vector2i.ZERO, image.get_size())
	var total := Color(0, 0, 0, 0)
	var read := 0
	for y in range(part.position.y, part.end.y, step):
		for x in range(part.position.x, part.end.x, step):
			total += image.get_pixel(x, y)
			read += 1
	total /= maxf(read, 1.0)
	return Color(total.r, total.g, total.b)


## How much light the engine makes of what a shader writes to ALBEDO: the curve in its
## own shaders (srgb_to_linear in the Compatibility renderer).
static func light_of(albedo: float) -> float:
	return albedo * (albedo * (albedo * 0.305306011 + 0.682171111) + 0.012522878)


## The other way round: what to write to ALBEDO for some amount of light.
static func albedo_of(light: float) -> float:
	var low := 0.0
	var high := 1.0
	for i in 20:
		var middle := (low + high) / 2.0
		if light_of(middle) < light:
			low = middle
		else:
			high = middle
	return (low + high) / 2.0
